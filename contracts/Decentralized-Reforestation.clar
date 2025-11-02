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

(define-constant MILESTONE_25_PERCENT u25)
(define-constant MILESTONE_50_PERCENT u50) 
(define-constant MILESTONE_75_PERCENT u75)
(define-constant MILESTONE_100_PERCENT u100)
(define-constant MILESTONE_BONUS_RATE u500000)

(define-constant BIODIVERSITY_BONUS_THRESHOLD u3)
(define-constant BIODIVERSITY_BONUS_RATE u200000)
(define-constant MAX_SPECIES_TRACKED u50)

(define-constant KG_CO2_PER_TREE_YEARLY u21)
(define-constant SURVIVAL_CHECK_BLOCKS u4320)
(define-constant ERR_TOO_EARLY_FOR_UPDATE (err u108))
(define-constant ERR_SURVIVAL_ALREADY_REPORTED (err u109))

(define-constant BADGE_BRONZE_TREES u100)
(define-constant BADGE_SILVER_TREES u500)
(define-constant BADGE_GOLD_TREES u1000)
(define-constant BADGE_DIAMOND_TREES u5000)

(define-constant BADGE_BRONZE_VERIFICATIONS u50)
(define-constant BADGE_SILVER_VERIFICATIONS u250)
(define-constant BADGE_GOLD_VERIFICATIONS u500)
(define-constant BADGE_DIAMOND_VERIFICATIONS u2500)

(define-constant BADGE_BRONZE_PROJECTS u1)
(define-constant BADGE_SILVER_PROJECTS u3)
(define-constant BADGE_GOLD_PROJECTS u5)
(define-constant BADGE_DIAMOND_PROJECTS u10)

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

(define-map project-milestones
  uint
  {
    milestone-25: bool,
    milestone-50: bool,
    milestone-75: bool,
    milestone-100: bool,
    total-bonus-distributed: uint
  }
)

(define-map project-contributions
  { project-id: uint, contributor: principal }
  uint
)

(define-read-only (get-project-milestones (project-id uint))
  (default-to
    { milestone-25: false, milestone-50: false, milestone-75: false, milestone-100: false, total-bonus-distributed: u0 }
    (map-get? project-milestones project-id)
  )
)

(define-read-only (get-project-contribution (project-id uint) (contributor principal))
  (default-to u0 (map-get? project-contributions { project-id: project-id, contributor: contributor }))
)

(define-read-only (calculate-progress-percentage (planted uint) (target uint))
  (if (is-eq target u0)
    u0
    (/ (* planted u100) target)
  )
)

(define-private (update-contributor-record (project-id uint) (contributor principal) (trees uint))
  (let ((current-contribution (get-project-contribution project-id contributor)))
    (map-set project-contributions 
      { project-id: project-id, contributor: contributor }
      (+ current-contribution trees)
    )
  )
)

(define-private (distribute-milestone-bonus (project-id uint) (milestone-percentage uint))
  (let 
    (
      (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
      (milestones (get-project-milestones project-id))
      (bonus-per-tree MILESTONE_BONUS_RATE)
      (eligible-trees (/ (* (get target-trees project) milestone-percentage) u100))
      (total-bonus (* eligible-trees bonus-per-tree))
    )
    (if (>= (get reward-pool project) total-bonus)
      (begin
        (map-set projects project-id
          (merge project { reward-pool: (- (get reward-pool project) total-bonus) })
        )
        (map-set project-milestones project-id
          (merge milestones { total-bonus-distributed: (+ (get total-bonus-distributed milestones) total-bonus) })
        )
        (ok total-bonus)
      )
      (ok u0)
    )
  )
)

(define-private (check-and-process-milestones (project-id uint))
  (let 
    (
      (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
      (milestones (get-project-milestones project-id))
      (progress (calculate-progress-percentage (get planted-trees project) (get target-trees project)))
    )
    (begin
      (if (and (>= progress MILESTONE_25_PERCENT) (not (get milestone-25 milestones)))
        (begin
          (map-set project-milestones project-id (merge milestones { milestone-25: true }))
          (try! (distribute-milestone-bonus project-id MILESTONE_25_PERCENT))
          true
        )
        true
      )
      (if (and (>= progress MILESTONE_50_PERCENT) (not (get milestone-50 milestones)))
        (begin
          (map-set project-milestones project-id (merge milestones { milestone-50: true }))
          (try! (distribute-milestone-bonus project-id MILESTONE_50_PERCENT))
          true
        )
        true
      )
      (if (and (>= progress MILESTONE_75_PERCENT) (not (get milestone-75 milestones)))
        (begin
          (map-set project-milestones project-id (merge milestones { milestone-75: true }))
          (try! (distribute-milestone-bonus project-id MILESTONE_75_PERCENT))
          true
        )
        true
      )
      (if (and (>= progress MILESTONE_100_PERCENT) (not (get milestone-100 milestones)))
        (begin
          (map-set project-milestones project-id (merge milestones { milestone-100: true }))
          (try! (distribute-milestone-bonus project-id MILESTONE_100_PERCENT))
          true
        )
        true
      )
      (ok true)
    )
  )
)



(define-map project-species
  { project-id: uint, species: (string-ascii 50) }
  uint
)

(define-map planting-species
  uint
  { species: (string-ascii 50), count: uint }
)

(define-read-only (get-project-species-count (project-id uint) (species (string-ascii 50)))
  (default-to u0 (map-get? project-species { project-id: project-id, species: species }))
)

(define-read-only (get-planting-species (planting-id uint))
  (map-get? planting-species planting-id)
)

(define-read-only (calculate-biodiversity-score (project-id uint))
  (let ((project (unwrap! (get-project project-id) u0)))
    (let ((species-variety (get-project-species-variety project-id)))
      (if (>= species-variety BIODIVERSITY_BONUS_THRESHOLD)
        (+ u100 (/ (* species-variety u20) u1))
        u100
      )
    )
  )
)

(define-private (get-project-species-variety (project-id uint))
  (fold + (map count-species (list 
    "oak" "pine" "maple" "birch" "cedar" "fir" "elm" "ash" "willow" "poplar"
  )) u0)
)

(define-private (count-species (species (string-ascii 50)))
  (if (> (get-project-species-count u1 species) u0) u1 u0)
)

(define-public (record-planting-with-species 
  (project-id uint) 
  (tree-count uint) 
  (location-details (string-ascii 200))
  (species (string-ascii 50))
)
  (let (
    (project (unwrap! (get-project project-id) ERR_INVALID_PROJECT))
    (planting-id (var-get next-planting-id))
    (planter tx-sender)
    (current-species-count (get-project-species-count project-id species))
  )
    (asserts! (get active project) ERR_PROJECT_INACTIVE)
    (asserts! (> tree-count u0) ERR_INVALID_AMOUNT)
    (asserts! (> (len location-details) u0) ERR_INVALID_PLANTING)
    (asserts! (> (len species) u0) ERR_INVALID_PLANTING)
    
    (map-set plantings planting-id {
      project-id: project-id,
      planter: planter,
      tree-count: tree-count,
      location-details: location-details,
      verified: false,
      verifier: none,
      reward-claimed: false,
      planted-at: stacks-block-height,
      verified-at: none
    })
    
    (map-set planting-species planting-id {
      species: species,
      count: tree-count
    })
    
    (map-set project-species 
      { project-id: project-id, species: species }
      (+ current-species-count tree-count)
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

(define-public (claim-reward-with-biodiversity-bonus (planting-id uint))
  (let (
    (planting (unwrap! (get-planting planting-id) ERR_INVALID_PLANTING))
    (project (unwrap! (get-project (get project-id planting)) ERR_INVALID_PROJECT))
    (base-reward (* (get tree-count planting) (var-get reward-per-tree)))
    (biodiversity-score (calculate-biodiversity-score (get project-id planting)))
    (bonus-reward (/ (* base-reward biodiversity-score) u100))
    (planter (get planter planting))
  )
    (asserts! (is-eq tx-sender planter) ERR_UNAUTHORIZED)
    (asserts! (get verified planting) ERR_NOT_VERIFIED)
    (asserts! (not (get reward-claimed planting)) ERR_ALREADY_VERIFIED)
    (asserts! (>= (get reward-pool project) bonus-reward) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? bonus-reward tx-sender planter)))
    
    (map-set plantings planting-id (merge planting { reward-claimed: true }))
    (map-set projects (get project-id planting)
      (merge project { reward-pool: (- (get reward-pool project) bonus-reward) })
    )
    
    (let ((current-stats (get-user-stats planter)))
      (map-set user-stats planter
        (merge current-stats { rewards-earned: (+ (get rewards-earned current-stats) bonus-reward) })
      )
    )
    
    (ok bonus-reward)
  )
)

(define-map planting-impact
  uint
  {
    estimated-co2-kg: uint,
    survival-rate: uint,
    last-survival-check: uint,
    survival-checks-count: uint,
    carbon-offset-value: uint
  }
)

(define-read-only (get-planting-impact (planting-id uint))
  (map-get? planting-impact planting-id)
)

(define-read-only (calculate-co2-absorption (planting-id uint))
  (let (
    (planting (unwrap! (get-planting planting-id) (err u0)))
    (impact (get-planting-impact planting-id))
  )
    (ok (match impact
      data (get estimated-co2-kg data)
      (* (get tree-count planting) KG_CO2_PER_TREE_YEARLY)
    ))
  )
)

(define-read-only (get-project-total-impact (project-id uint))
  (let ((project (unwrap! (get-project project-id) (err u0))))
    (ok {
      total-trees: (get planted-trees project),
      estimated-co2-yearly: (* (get planted-trees project) KG_CO2_PER_TREE_YEARLY)
    })
  )
)

(define-public (initialize-planting-impact (planting-id uint))
  (let (
    (planting (unwrap! (get-planting planting-id) ERR_INVALID_PLANTING))
    (co2-estimate (* (get tree-count planting) KG_CO2_PER_TREE_YEARLY))
  )
    (asserts! (is-eq tx-sender (get planter planting)) ERR_UNAUTHORIZED)
    (asserts! (get verified planting) ERR_NOT_VERIFIED)
    (asserts! (is-none (get-planting-impact planting-id)) ERR_ALREADY_VERIFIED)
    
    (map-set planting-impact planting-id {
      estimated-co2-kg: co2-estimate,
      survival-rate: u100,
      last-survival-check: stacks-block-height,
      survival-checks-count: u0,
      carbon-offset-value: co2-estimate
    })
    (ok true)
  )
)

(define-public (report-survival-rate (planting-id uint) (current-survival-rate uint))
  (let (
    (planting (unwrap! (get-planting planting-id) ERR_INVALID_PLANTING))
    (impact (unwrap! (get-planting-impact planting-id) ERR_INVALID_PLANTING))
  )
    (asserts! (is-eq tx-sender (get planter planting)) ERR_UNAUTHORIZED)
    (asserts! (<= current-survival-rate u100) ERR_INVALID_AMOUNT)
    (asserts! (> (- stacks-block-height (get last-survival-check impact)) SURVIVAL_CHECK_BLOCKS) ERR_TOO_EARLY_FOR_UPDATE)
    
    (let ((new-carbon-value (/ (* (get estimated-co2-kg impact) current-survival-rate) u100)))
      (map-set planting-impact planting-id (merge impact {
        survival-rate: current-survival-rate,
        last-survival-check: stacks-block-height,
        survival-checks-count: (+ (get survival-checks-count impact) u1),
        carbon-offset-value: new-carbon-value
      }))
      (ok new-carbon-value)
    )
  )
)

(define-map user-badges
  principal
  {
    planter-tier: uint,
    verifier-tier: uint,
    creator-tier: uint,
    total-badges: uint,
    last-updated: uint
  }
)

(define-read-only (get-user-badges (user principal))
  (default-to
    { planter-tier: u0, verifier-tier: u0, creator-tier: u0, total-badges: u0, last-updated: u0 }
    (map-get? user-badges user)
  )
)

(define-read-only (calculate-planter-tier (trees-planted uint))
  (if (>= trees-planted BADGE_DIAMOND_TREES) u4
    (if (>= trees-planted BADGE_GOLD_TREES) u3
      (if (>= trees-planted BADGE_SILVER_TREES) u2
        (if (>= trees-planted BADGE_BRONZE_TREES) u1 u0)
      )
    )
  )
)

(define-read-only (calculate-verifier-tier (trees-verified uint))
  (if (>= trees-verified BADGE_DIAMOND_VERIFICATIONS) u4
    (if (>= trees-verified BADGE_GOLD_VERIFICATIONS) u3
      (if (>= trees-verified BADGE_SILVER_VERIFICATIONS) u2
        (if (>= trees-verified BADGE_BRONZE_VERIFICATIONS) u1 u0)
      )
    )
  )
)

(define-read-only (calculate-creator-tier (projects-created uint))
  (if (>= projects-created BADGE_DIAMOND_PROJECTS) u4
    (if (>= projects-created BADGE_GOLD_PROJECTS) u3
      (if (>= projects-created BADGE_SILVER_PROJECTS) u2
        (if (>= projects-created BADGE_BRONZE_PROJECTS) u1 u0)
      )
    )
  )
)

(define-public (update-user-badges (user principal))
  (let (
    (stats (get-user-stats user))
    (planter-tier (calculate-planter-tier (get trees-planted stats)))
    (verifier-tier (calculate-verifier-tier (get trees-verified stats)))
    (creator-tier (calculate-creator-tier (get projects-created stats)))
    (total-badges (+ planter-tier (+ verifier-tier creator-tier)))
  )
    (map-set user-badges user {
      planter-tier: planter-tier,
      verifier-tier: verifier-tier,
      creator-tier: creator-tier,
      total-badges: total-badges,
      last-updated: stacks-block-height
    })
    (ok { planter-tier: planter-tier, verifier-tier: verifier-tier, creator-tier: creator-tier })
  )
)