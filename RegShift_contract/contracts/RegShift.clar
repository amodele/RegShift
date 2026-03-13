;; title: RegShift
;; version: 1.0.0
;; summary: Regulatory environment shift tracking and compliance cost management
;; description: RegShift synthesizes regulatory-environment pivots, policy-change
;;   probability, and compliance-cost trajectories on-chain. It allows authorized
;;   analysts to register regulatory domains, record policy-change signals with
;;   probability scores, and track compliance-cost data points over time.

;; =====================
;; Constants
;; =====================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-DOMAIN-EXISTS (err u1001))
(define-constant ERR-DOMAIN-NOT-FOUND (err u1002))
(define-constant ERR-INVALID-PROBABILITY (err u1003))
(define-constant ERR-INVALID-COST (err u1004))
(define-constant ERR-SIGNAL-NOT-FOUND (err u1005))
(define-constant ERR-ANALYST-EXISTS (err u1006))
(define-constant ERR-ANALYST-NOT-FOUND (err u1007))
(define-constant ERR-DOMAIN-INACTIVE (err u1008))
(define-constant ERR-INVALID-INPUT (err u1009))

;; Probability is stored as basis points (0-10000 = 0%-100%)
(define-constant MAX-PROBABILITY u10000)

;; =====================
;; Data Variables
;; =====================

;; Auto-incrementing counters
(define-data-var next-domain-id uint u1)
(define-data-var next-signal-id uint u1)
(define-data-var next-cost-entry-id uint u1)

;; Global statistics
(define-data-var total-domains uint u0)
(define-data-var total-signals uint u0)
(define-data-var total-cost-entries uint u0)

;; =====================
;; Data Maps
;; =====================

;; Authorized analysts who can submit data
(define-map analysts
  principal
  {
    name: (string-ascii 64),
    registered-at: uint,
    active: bool
  }
)

;; Regulatory domains (e.g., "fintech", "healthcare", "energy")
(define-map domains
  uint
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    creator: principal,
    created-at: uint,
    active: bool,
    signal-count: uint,
    cost-entry-count: uint
  }
)

;; Lookup domain ID by name
(define-map domain-name-to-id
  (string-ascii 64)
  uint
)

;; Policy-change signals with probability scores
(define-map policy-signals
  uint
  {
    domain-id: uint,
    title: (string-ascii 128),
    description: (string-ascii 256),
    probability-bps: uint,
    impact-score: uint,
    analyst: principal,
    created-at: uint,
    updated-at: uint
  }
)

;; Compliance-cost trajectory data points
(define-map cost-entries
  uint
  {
    domain-id: uint,
    period-label: (string-ascii 32),
    cost-amount: uint,
    currency-code: (string-ascii 8),
    analyst: principal,
    recorded-at: uint
  }
)

;; Aggregate cost tracking per domain
(define-map domain-cost-summary
  uint
  {
    total-cost: uint,
    entry-count: uint,
    latest-cost: uint,
    latest-period: (string-ascii 32)
  }
)

;; =====================
;; Private Functions
;; =====================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-authorized-analyst)
  (match (map-get? analysts tx-sender)
    analyst (get active analyst)
    false
  )
)

(define-private (is-owner-or-analyst)
  (or (is-contract-owner) (is-authorized-analyst))
)

;; =====================
;; Public Functions
;; =====================

;; --- Analyst Management ---

;; Register a new analyst (owner only)
(define-public (register-analyst (analyst-address principal) (name (string-ascii 64)))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? analysts analyst-address)) ERR-ANALYST-EXISTS)
    (map-set analysts analyst-address {
      name: name,
      registered-at: stacks-block-height,
      active: true
    })
    (ok true)
  )
)

;; Deactivate an analyst (owner only)
(define-public (deactivate-analyst (analyst-address principal))
  (let
    (
      (analyst (unwrap! (map-get? analysts analyst-address) ERR-ANALYST-NOT-FOUND))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set analysts analyst-address (merge analyst { active: false }))
    (ok true)
  )
)

;; Reactivate an analyst (owner only)
(define-public (reactivate-analyst (analyst-address principal))
  (let
    (
      (analyst (unwrap! (map-get? analysts analyst-address) ERR-ANALYST-NOT-FOUND))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set analysts analyst-address (merge analyst { active: true }))
    (ok true)
  )
)

;; --- Domain Management ---

;; Create a new regulatory domain
(define-public (create-domain (name (string-ascii 64)) (description (string-ascii 256)))
  (let
    (
      (domain-id (var-get next-domain-id))
    )
    (asserts! (is-owner-or-analyst) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? domain-name-to-id name)) ERR-DOMAIN-EXISTS)
    (map-set domains domain-id {
      name: name,
      description: description,
      creator: tx-sender,
      created-at: stacks-block-height,
      active: true,
      signal-count: u0,
      cost-entry-count: u0
    })
    (map-set domain-name-to-id name domain-id)
    (map-set domain-cost-summary domain-id {
      total-cost: u0,
      entry-count: u0,
      latest-cost: u0,
      latest-period: ""
    })
    (var-set next-domain-id (+ domain-id u1))
    (var-set total-domains (+ (var-get total-domains) u1))
    (ok domain-id)
  )
)

;; Deactivate a regulatory domain (owner only)
(define-public (deactivate-domain (domain-id uint))
  (let
    (
      (domain (unwrap! (map-get? domains domain-id) ERR-DOMAIN-NOT-FOUND))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set domains domain-id (merge domain { active: false }))
    (ok true)
  )
)

;; --- Policy Signal Management ---

;; Record a new policy-change signal with probability
(define-public (record-policy-signal
    (domain-id uint)
    (title (string-ascii 128))
    (description (string-ascii 256))
    (probability-bps uint)
    (impact-score uint)
  )
  (let
    (
      (signal-id (var-get next-signal-id))
      (domain (unwrap! (map-get? domains domain-id) ERR-DOMAIN-NOT-FOUND))
    )
    (asserts! (is-owner-or-analyst) ERR-NOT-AUTHORIZED)
    (asserts! (get active domain) ERR-DOMAIN-INACTIVE)
    (asserts! (<= probability-bps MAX-PROBABILITY) ERR-INVALID-PROBABILITY)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (<= impact-score u100) ERR-INVALID-INPUT)
    (map-set policy-signals signal-id {
      domain-id: domain-id,
      title: title,
      description: description,
      probability-bps: probability-bps,
      impact-score: impact-score,
      analyst: tx-sender,
      created-at: stacks-block-height,
      updated-at: stacks-block-height
    })
    ;; Update domain signal count
    (map-set domains domain-id
      (merge domain { signal-count: (+ (get signal-count domain) u1) })
    )
    (var-set next-signal-id (+ signal-id u1))
    (var-set total-signals (+ (var-get total-signals) u1))
    (ok signal-id)
  )
)

;; Update the probability of an existing signal
(define-public (update-signal-probability (signal-id uint) (new-probability-bps uint))
  (let
    (
      (signal (unwrap! (map-get? policy-signals signal-id) ERR-SIGNAL-NOT-FOUND))
    )
    (asserts! (is-owner-or-analyst) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-probability-bps MAX-PROBABILITY) ERR-INVALID-PROBABILITY)
    (map-set policy-signals signal-id
      (merge signal {
        probability-bps: new-probability-bps,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Update the impact score of an existing signal
(define-public (update-signal-impact (signal-id uint) (new-impact-score uint))
  (let
    (
      (signal (unwrap! (map-get? policy-signals signal-id) ERR-SIGNAL-NOT-FOUND))
    )
    (asserts! (is-owner-or-analyst) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-impact-score u100) ERR-INVALID-INPUT)
    (map-set policy-signals signal-id
      (merge signal {
        impact-score: new-impact-score,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; --- Compliance Cost Tracking ---

;; Record a compliance-cost data point
(define-public (record-cost-entry
    (domain-id uint)
    (period-label (string-ascii 32))
    (cost-amount uint)
    (currency-code (string-ascii 8))
  )
  (let
    (
      (entry-id (var-get next-cost-entry-id))
      (domain (unwrap! (map-get? domains domain-id) ERR-DOMAIN-NOT-FOUND))
      (current-summary (unwrap! (map-get? domain-cost-summary domain-id) ERR-DOMAIN-NOT-FOUND))
    )
    (asserts! (is-owner-or-analyst) ERR-NOT-AUTHORIZED)
    (asserts! (get active domain) ERR-DOMAIN-INACTIVE)
    (asserts! (> cost-amount u0) ERR-INVALID-COST)
    (asserts! (> (len period-label) u0) ERR-INVALID-INPUT)
    (asserts! (> (len currency-code) u0) ERR-INVALID-INPUT)
    (map-set cost-entries entry-id {
      domain-id: domain-id,
      period-label: period-label,
      cost-amount: cost-amount,
      currency-code: currency-code,
      analyst: tx-sender,
      recorded-at: stacks-block-height
    })
    ;; Update domain cost summary
    (map-set domain-cost-summary domain-id {
      total-cost: (+ (get total-cost current-summary) cost-amount),
      entry-count: (+ (get entry-count current-summary) u1),
      latest-cost: cost-amount,
      latest-period: period-label
    })
    ;; Update domain entry count
    (map-set domains domain-id
      (merge domain { cost-entry-count: (+ (get cost-entry-count domain) u1) })
    )
    (var-set next-cost-entry-id (+ entry-id u1))
    (var-set total-cost-entries (+ (var-get total-cost-entries) u1))
    (ok entry-id)
  )
)

;; =====================
;; Read-Only Functions
;; =====================

;; Get analyst info
(define-read-only (get-analyst (analyst-address principal))
  (map-get? analysts analyst-address)
)

;; Check if an address is an active analyst
(define-read-only (is-active-analyst (analyst-address principal))
  (match (map-get? analysts analyst-address)
    analyst (get active analyst)
    false
  )
)

;; Get domain by ID
(define-read-only (get-domain (domain-id uint))
  (map-get? domains domain-id)
)

;; Get domain ID by name
(define-read-only (get-domain-id-by-name (name (string-ascii 64)))
  (map-get? domain-name-to-id name)
)

;; Get policy signal by ID
(define-read-only (get-policy-signal (signal-id uint))
  (map-get? policy-signals signal-id)
)

;; Get cost entry by ID
(define-read-only (get-cost-entry (entry-id uint))
  (map-get? cost-entries entry-id)
)

;; Get domain cost summary
(define-read-only (get-domain-cost-summary (domain-id uint))
  (map-get? domain-cost-summary domain-id)
)

;; Get average cost for a domain (returns total-cost / entry-count)
(define-read-only (get-domain-average-cost (domain-id uint))
  (match (map-get? domain-cost-summary domain-id)
    summary
      (if (> (get entry-count summary) u0)
        (ok (/ (get total-cost summary) (get entry-count summary)))
        (ok u0)
      )
    ERR-DOMAIN-NOT-FOUND
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-domains: (var-get total-domains),
    total-signals: (var-get total-signals),
    total-cost-entries: (var-get total-cost-entries)
  }
)

;; Get next IDs (useful for off-chain indexing)
(define-read-only (get-next-ids)
  {
    next-domain-id: (var-get next-domain-id),
    next-signal-id: (var-get next-signal-id),
    next-cost-entry-id: (var-get next-cost-entry-id)
  }
)

;; Compute a weighted risk score for a signal (probability * impact / 100)
(define-read-only (get-signal-risk-score (signal-id uint))
  (match (map-get? policy-signals signal-id)
    signal
      (ok (/ (* (get probability-bps signal) (get impact-score signal)) u100))
    ERR-SIGNAL-NOT-FOUND
  )
)
