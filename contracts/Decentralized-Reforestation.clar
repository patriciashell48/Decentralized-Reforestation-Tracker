(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_PROJECT (err u101))
(define-constant ERR_INVALID_PLANTING (err u102))
(define-constant ERR_ALREADY_VERIFIED (err u103))
(define-constant ERR_NOT_VERIFIED (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_PROJECT_INACTIVE (err u107))
(define-constant MAX_LEADERBOARD_SIZE u10)

(define-data-var next-project-id uint u1)
(define-data-var next-planting-id uint u1)
(define-data-var reward-per-tree uint u1000000)
(define-data-var leaderboard-planter-count uint u0)
(define-data-var leaderboard-verifier-count uint u0)
(define-data-var leaderboard-creator-count uint u0)

(define-map projects
  uint
  {
    creator: principal,
    name: (string-ascii 100),
    location: (string-ascii 100),
    target-trees: uint,
    planted-trees: uint,
    reward-pool: uint,
    active: bool,
    created-at: uint
  }
)

(define-map plantings
  uint
  {
    project-id: uint,
    planter: principal,
    tree-count: uint,
    location-details: (string-ascii 200),
    verified: bool,
    verifier: (optional principal),
    reward-claimed: bool,
    planted-at: uint,
    verified-at: (optional uint)
  }
)

(define-map project-verifiers
  { project-id: uint, verifier: principal }
  bool
)

(define-map user-stats
  principal
  {
    trees-planted: uint,
    trees-verified: uint,
    rewards-earned: uint,
    projects-created: uint
  }
)

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-planting (planting-id uint))
  (map-get? plantings planting-id)
)

(define-read-only (get-user-stats (user principal))
  (default-to
    { trees-planted: u0, trees-verified: u0, rewards-earned: u0, projects-created: u0 }
    (map-get? user-stats user)
  )
)

(define-read-only (is-project-verifier (project-id uint) (verifier principal))
  (default-to false (map-get? project-verifiers { project-id: project-id, verifier: verifier }))
)

(define-read-only (get-reward-per-tree)
  (var-get reward-per-tree)
)

(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

(define-read-only (get-next-planting-id)
  (var-get next-planting-id)
)

(define-public (create-project (name (string-ascii 100)) (location (string-ascii 100)) (target-trees uint))
  (let
    (
      (project-id (var-get next-project-id))
      (creator tx-sender)
    )
    (asserts! (> target-trees u0) ERR_INVALID_AMOUNT)
    (asserts! (> (len name) u0) ERR_INVALID_PROJECT)
    (asserts! (> (len location) u0) ERR_INVALID_PROJECT)
    
    (map-set projects project-id
      {
        creator: creator,
        name: name,
        location: location,
        target-trees: target-trees,
        planted-trees: u0,
        reward-pool: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    
    (map-set project-verifiers { project-id: project-id, verifier: creator } true)
    
    (let ((current-stats (get-user-stats creator)))
      (map-set user-stats creator
        (merge current-stats { projects-created: (+ (get projects-created current-stats) u1) })
      )
    )
    
    (var-set next-project-id (+ project-id u1))
    (ok project-id)
  )
)

(define-public (fund-project (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
    )
    (asserts! (get active project) ERR_PROJECT_INACTIVE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set projects project-id
      (merge project { reward-pool: (+ (get reward-pool project) amount) })
    )
    
    (ok true)
  )
)

(define-public (add-verifier (project-id uint) (verifier principal))
  (let
    (
      (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
    )
    (asserts! (is-eq tx-sender (get creator project)) ERR_UNAUTHORIZED)
    (asserts! (get active project) ERR_PROJECT_INACTIVE)
    
    (map-set project-verifiers { project-id: project-id, verifier: verifier } true)
    (ok true)
  )
)

(define-public (record-planting (project-id uint) (tree-count uint) (location-details (string-ascii 200)))
  (let
    (
      (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
      (planting-id (var-get next-planting-id))
      (planter tx-sender)
    )
    (asserts! (get active project) ERR_PROJECT_INACTIVE)
    (asserts! (> tree-count u0) ERR_INVALID_AMOUNT)
    (asserts! (> (len location-details) u0) ERR_INVALID_PLANTING)
    
    (map-set plantings planting-id
      {
        project-id: project-id,
        planter: planter,
        tree-count: tree-count,
        location-details: location-details,
        verified: false,
        verifier: none,
        reward-claimed: false,
        planted-at: stacks-block-height,
        verified-at: none
      }
    )
    
    (let ((current-stats (get-user-stats planter)))
      (map-set user-stats planter
        (merge current-stats { trees-planted: (+ (get trees-planted current-stats) tree-count) })
      )
    )
    
    (var-set next-planting-id (+ planting-id u1))
    (ok planting-id)
  )
)

(define-public (verify-planting (planting-id uint))
  (let
    (
      (planting (unwrap! (get-planting planting-id) ERR_INVALID_PLANTING))
      (project (unwrap! (get-project (get project-id planting)) ERR_INVALID_PROJECT))
      (verifier tx-sender)
    )
    (asserts! (is-project-verifier (get project-id planting) verifier) ERR_UNAUTHORIZED)
    (asserts! (not (get verified planting)) ERR_ALREADY_VERIFIED)
    (asserts! (get active project) ERR_PROJECT_INACTIVE)
    
    (map-set plantings planting-id
      (merge planting 
        { 
          verified: true, 
          verifier: (some verifier),
          verified-at: (some stacks-block-height)
        }
      )
    )
    
    (map-set projects (get project-id planting)
      (merge project 
        { planted-trees: (+ (get planted-trees project) (get tree-count planting)) }
      )
    )
    
    (let ((current-stats (get-user-stats verifier)))
      (map-set user-stats verifier
        (merge current-stats { trees-verified: (+ (get trees-verified current-stats) (get tree-count planting)) })
      )
    )
    
    (ok true)
  )
)

(define-public (claim-reward (planting-id uint))
  (let
    (
      (planting (unwrap! (get-planting planting-id) ERR_INVALID_PLANTING))
      (project (unwrap! (get-project (get project-id planting)) ERR_INVALID_PROJECT))
      (reward-amount (* (get tree-count planting) (var-get reward-per-tree)))
      (planter (get planter planting))
    )
    (asserts! (is-eq tx-sender planter) ERR_UNAUTHORIZED)
    (asserts! (get verified planting) ERR_NOT_VERIFIED)
    (asserts! (not (get reward-claimed planting)) ERR_ALREADY_VERIFIED)
    (asserts! (>= (get reward-pool project) reward-amount) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? reward-amount tx-sender planter)))
    
    (map-set plantings planting-id
      (merge planting { reward-claimed: true })
    )
    
    (map-set projects (get project-id planting)
      (merge project { reward-pool: (- (get reward-pool project) reward-amount) })
    )
    
    (let ((current-stats (get-user-stats planter)))
      (map-set user-stats planter
        (merge current-stats { rewards-earned: (+ (get rewards-earned current-stats) reward-amount) })
      )
    )
    
    (ok reward-amount)
  )
)

(define-public (set-reward-per-tree (new-reward uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> new-reward u0) ERR_INVALID_AMOUNT)
    (var-set reward-per-tree new-reward)
    (ok true)
  )
)

(define-public (deactivate-project (project-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
    )
    (asserts! (is-eq tx-sender (get creator project)) ERR_UNAUTHORIZED)
    
    (map-set projects project-id
      (merge project { active: false })
    )
    
    (ok true)
  )
)



(define-map leaderboard-planters
  uint
  { user: principal, trees-planted: uint }
)

(define-map leaderboard-verifiers
  uint
  { user: principal, trees-verified: uint }
)

(define-map leaderboard-creators
  uint
  { user: principal, projects-created: uint }
)
(define-private (is-some-planter (entry (optional { user: principal, trees-planted: uint })))
  (is-some entry)
)

(define-private (is-some-verifier (entry (optional { user: principal, trees-verified: uint })))
  (is-some entry)
)

(define-private (is-some-creator (entry (optional { user: principal, projects-created: uint })))
  (is-some entry)
)

(define-read-only (get-top-planters)
  (filter is-some-planter (map get-leaderboard-planter-entry (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)))
)

(define-read-only (get-top-verifiers)
  (filter is-some-verifier (map get-leaderboard-verifier-entry (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)))
)

(define-read-only (get-top-creators)
  (filter is-some-creator (map get-leaderboard-creator-entry (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)))
)

(define-read-only (get-leaderboard-planter-entry (index uint))
  (map-get? leaderboard-planters index)
)

(define-read-only (get-leaderboard-verifier-entry (index uint))
  (map-get? leaderboard-verifiers index)
)

(define-read-only (get-leaderboard-creator-entry (index uint))
  (map-get? leaderboard-creators index)
)

(define-public (refresh-leaderboard-entry (user principal))
  (let ((stats (get-user-stats user)))
    (let ((count (var-get leaderboard-planter-count)))
      (if (< count MAX_LEADERBOARD_SIZE)
        (begin
          (map-set leaderboard-planters count { user: user, trees-planted: (get trees-planted stats) })
          (var-set leaderboard-planter-count (+ count u1))
          (ok true)
        )
        (ok false)
      )
    )
  )
)