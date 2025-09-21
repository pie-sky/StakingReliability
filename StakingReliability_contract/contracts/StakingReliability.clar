
;; title: StakingReliability
;; version: 1.0.0
;; summary: Address reputation system for staking behavior and commitment scoring
;; description: This contract tracks and scores staking behavior to build reputation scores for addresses

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-ALREADY-STAKED (err u102))
(define-constant ERR-NOT-STAKED (err u103))
(define-constant ERR-INSUFFICIENT-STAKE (err u104))
(define-constant ERR-INVALID-DURATION (err u105))
(define-constant ERR-STAKE-LOCKED (err u106))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX minimum
(define-constant MIN-STAKE-DURATION u144) ;; ~1 day in blocks
(define-constant MAX-REPUTATION-SCORE u1000)
(define-constant BASE-REPUTATION u100)

;; Data variables
(define-data-var total-staked uint u0)
(define-data-var total-stakers uint u0)

;; Staking information for each address
(define-map stakes
  { staker: principal }
  {
    amount: uint,
    start-block: uint,
    duration: uint,
    auto-renew: bool,
    total-staked-amount: uint,
    total-staking-duration: uint
  }
)

;; Reputation scores for addresses
(define-map reputation-scores
  { address: principal }
  {
    score: uint,
    last-updated: uint,
    stake-history-count: uint,
    total-commitment-score: uint,
    reliability-rating: uint
  }
)

;; Slash events tracking
(define-map slash-history
  { address: principal }
  {
    slash-count: uint,
    total-slashed-amount: uint,
    last-slash-block: uint
  }
)

;; Public function to stake STX
(define-public (stake (amount uint) (duration uint) (auto-renew bool))
  (let
    (
      (staker tx-sender)
      (current-block block-height)
    )
    (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (>= duration MIN-STAKE-DURATION) ERR-INVALID-DURATION)
    (asserts! (is-none (map-get? stakes { staker: staker })) ERR-ALREADY-STAKED)

    ;; Transfer STX to contract
    (try! (stx-transfer? amount staker (as-contract tx-sender)))

    ;; Record stake
    (map-set stakes
      { staker: staker }
      {
        amount: amount,
        start-block: current-block,
        duration: duration,
        auto-renew: auto-renew,
        total-staked-amount: amount,
        total-staking-duration: duration
      }
    )

    ;; Update totals
    (var-set total-staked (+ (var-get total-staked) amount))
    (var-set total-stakers (+ (var-get total-stakers) u1))

    ;; Update reputation
    (let ((reputation-result (update-reputation staker)))
      (ok true)
    )
  )
)

;; Public function to unstake STX
(define-public (unstake)
  (let
    (
      (staker tx-sender)
      (stake-info (unwrap! (map-get? stakes { staker: staker }) ERR-NOT-STAKED))
      (current-block block-height)
      (stake-end-block (+ (get start-block stake-info) (get duration stake-info)))
    )
    (asserts! (>= current-block stake-end-block) ERR-STAKE-LOCKED)

    ;; Transfer STX back to staker
    (try! (as-contract (stx-transfer? (get amount stake-info) tx-sender staker)))

    ;; Update stake history in map before removing
    (map-set stakes
      { staker: staker }
      {
        amount: u0,
        start-block: (get start-block stake-info),
        duration: (get duration stake-info),
        auto-renew: false,
        total-staked-amount: (get total-staked-amount stake-info),
        total-staking-duration: (+ (get total-staking-duration stake-info) (get duration stake-info))
      }
    )

    ;; Update totals
    (var-set total-staked (- (var-get total-staked) (get amount stake-info)))
    (var-set total-stakers (- (var-get total-stakers) u1))

    ;; Update reputation for successful completion
    (let ((reputation-result (update-reputation staker)))
      ;; Remove active stake
      (map-delete stakes { staker: staker })
      (ok (get amount stake-info))
    )
  )
)

;; Public function to extend stake duration
(define-public (extend-stake (additional-duration uint))
  (let
    (
      (staker tx-sender)
      (stake-info (unwrap! (map-get? stakes { staker: staker }) ERR-NOT-STAKED))
    )
    (asserts! (> additional-duration u0) ERR-INVALID-DURATION)

    ;; Update stake with extended duration
    (map-set stakes
      { staker: staker }
      (merge stake-info {
        duration: (+ (get duration stake-info) additional-duration),
        total-staking-duration: (+ (get total-staking-duration stake-info) additional-duration)
      })
    )

    ;; Update reputation for commitment
    (let ((reputation-result (update-reputation staker)))
      (ok true)
    )
  )
)

;; Admin function to slash a staker for bad behavior
(define-public (slash-staker (staker principal) (slash-amount uint) (reason (string-ascii 100)))
  (let
    (
      (stake-info (unwrap! (map-get? stakes { staker: staker }) ERR-NOT-STAKED))
      (current-slash-history (default-to
        { slash-count: u0, total-slashed-amount: u0, last-slash-block: u0 }
        (map-get? slash-history { address: staker })
      ))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= slash-amount (get amount stake-info)) ERR-INSUFFICIENT-STAKE)

    ;; Update slash history
    (map-set slash-history
      { address: staker }
      {
        slash-count: (+ (get slash-count current-slash-history) u1),
        total-slashed-amount: (+ (get total-slashed-amount current-slash-history) slash-amount),
        last-slash-block: block-height
      }
    )

    ;; Reduce stake amount
    (map-set stakes
      { staker: staker }
      (merge stake-info { amount: (- (get amount stake-info) slash-amount) })
    )

    ;; Update totals
    (var-set total-staked (- (var-get total-staked) slash-amount))

    ;; Penalize reputation
    (let ((penalize-result (penalize-reputation staker slash-amount)))
      (ok true)
    )
  )
)

;; Private function to update reputation score
(define-private (update-reputation (address principal))
  (let
    (
      (current-reputation (default-to
        { score: BASE-REPUTATION, last-updated: u0, stake-history-count: u0, total-commitment-score: u0, reliability-rating: u0 }
        (map-get? reputation-scores { address: address })
      ))
      (stake-info (map-get? stakes { staker: address }))
      (slash-info (default-to
        { slash-count: u0, total-slashed-amount: u0, last-slash-block: u0 }
        (map-get? slash-history { address: address })
      ))
    )
    (if (is-some stake-info)
      (let
        (
          (some-stake (unwrap-panic stake-info))
          (commitment-score (calculate-commitment-score
            (get total-staked-amount some-stake)
            (get total-staking-duration some-stake)
          ))
          (reliability-score (calculate-reliability-score (get slash-count slash-info)))
          (new-score (calculate-overall-score commitment-score reliability-score))
        )
        (map-set reputation-scores
          { address: address }
          {
            score: new-score,
            last-updated: block-height,
            stake-history-count: (+ (get stake-history-count current-reputation) u1),
            total-commitment-score: commitment-score,
            reliability-rating: reliability-score
          }
        )
        (ok true)
      )
      (ok true) ;; No active stake, keep current reputation
    )
  )
)

;; Private function to penalize reputation for slashing
(define-private (penalize-reputation (address principal) (slash-amount uint))
  (let
    (
      (current-reputation (default-to
        { score: BASE-REPUTATION, last-updated: u0, stake-history-count: u0, total-commitment-score: u0, reliability-rating: u0 }
        (map-get? reputation-scores { address: address })
      ))
      (penalty (/ slash-amount u10000)) ;; Penalty based on slash amount
      (new-score (if (> (get score current-reputation) penalty)
                    (- (get score current-reputation) penalty)
                    u0))
    )
    (map-set reputation-scores
      { address: address }
      (merge current-reputation {
        score: new-score,
        last-updated: block-height,
        reliability-rating: (if (> (get reliability-rating current-reputation) penalty)
                              (- (get reliability-rating current-reputation) penalty)
                              u0)
      })
    )
    (ok true)
  )
)

;; Private function to calculate commitment score
(define-private (calculate-commitment-score (total-amount uint) (total-duration uint))
  (let
    (
      (amount-score (if (> (/ total-amount u100000) u400) u400 (/ total-amount u100000))) ;; Max 400 points for amount
      (duration-score (if (> (/ total-duration u100) u400) u400 (/ total-duration u100))) ;; Max 400 points for duration
    )
    (+ amount-score duration-score)
  )
)

;; Private function to calculate reliability score
(define-private (calculate-reliability-score (slash-count uint))
  (if (is-eq slash-count u0)
    u200 ;; Perfect reliability
    (if (> (* slash-count u50) u200) u0 (- u200 (* slash-count u50))) ;; Reduce by 50 per slash
  )
)

;; Private function to calculate overall score
(define-private (calculate-overall-score (commitment uint) (reliability uint))
  (if (> (+ commitment reliability) MAX-REPUTATION-SCORE) MAX-REPUTATION-SCORE (+ commitment reliability))
)

;; Read-only function to get stake info
(define-read-only (get-stake-info (staker principal))
  (map-get? stakes { staker: staker })
)

;; Read-only function to get reputation score
(define-read-only (get-reputation-score (address principal))
  (default-to
    { score: BASE-REPUTATION, last-updated: u0, stake-history-count: u0, total-commitment-score: u0, reliability-rating: u0 }
    (map-get? reputation-scores { address: address })
  )
)

;; Read-only function to get slash history
(define-read-only (get-slash-history (address principal))
  (default-to
    { slash-count: u0, total-slashed-amount: u0, last-slash-block: u0 }
    (map-get? slash-history { address: address })
  )
)

;; Read-only function to check if stake is locked
(define-read-only (is-stake-locked (staker principal))
  (match (map-get? stakes { staker: staker })
    some-stake (< block-height (+ (get start-block some-stake) (get duration some-stake)))
    false
  )
)

;; Read-only function to get contract stats
(define-read-only (get-contract-stats)
  {
    total-staked: (var-get total-staked),
    total-stakers: (var-get total-stakers),
    contract-balance: (stx-get-balance (as-contract tx-sender))
  }
)

;; Read-only function to get reputation tier
(define-read-only (get-reputation-tier (address principal))
  (let
    (
      (score (get score (get-reputation-score address)))
    )
    (if (>= score u800)
      "excellent"
      (if (>= score u600)
        "good"
        (if (>= score u400)
          "fair"
          (if (>= score u200)
            "poor"
            "very-poor"
          )
        )
      )
    )
  )
)
