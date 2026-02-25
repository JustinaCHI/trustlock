;; TrustLock: Peer-to-Peer Escrow Settlement Layer
;; Enables:
;; 1. Depositors to open escrow agreements with attached terms
;; 2. Arbiters to review and release or dispute funds
;; 3. Beneficiaries to withdraw on confirmed release
;; 4. Protocol to collect a settlement fee on each release

(define-constant protocol-owner tx-sender)

;; Error codes
(define-constant err-access-denied (err u800))
(define-constant err-escrow-duplicate (err u801))
(define-constant err-escrow-not-found (err u802))
(define-constant err-escrow-settled (err u803))
(define-constant err-escrow-open (err u804))
(define-constant err-terms-rejected (err u805))
(define-constant err-not-arbiter (err u806))
(define-constant err-not-depositor (err u807))
(define-constant err-beneficiary-set (err u808))
(define-constant err-release-window-bad (err u809))
(define-constant err-terms-hash-bad (err u810))
(define-constant err-owner-only (err u811))
(define-constant err-dispute-closed (err u812))
(define-constant err-ref-code-empty (err u813))
(define-constant err-terms-empty (err u814))
(define-constant err-asset-type-empty (err u815))

;; Escrow ledger
(define-map escrows
  { escrow-id: uint }
  {
    depositor: principal,
    ref-code: (string-ascii 64),
    terms: (string-ascii 256),
    asset-type: (string-ascii 256),
    opened-block: uint,
    release-deadline: uint,
    terms-hash: uint,
    top-collateral: uint,
    lead-arbiter: (optional principal),
    dispute-open: bool,
    settled: bool
  }
)

(define-map arbiter-bonds
  { escrow-id: uint, arbiter: principal }
  { bond-amount: uint, bonded-block: uint }
)

;; Escrow counter
(define-data-var escrow-counter uint u1)

;; Settlement fee (basis points)
(define-data-var settlement-fee-bps uint u100)

;; Queries

(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows { escrow-id: escrow-id })
)

(define-read-only (get-arbiter-bond (escrow-id uint) (arbiter principal))
  (map-get? arbiter-bonds { escrow-id: escrow-id, arbiter: arbiter })
)

(define-read-only (escrow-exists (escrow-id uint))
  (is-some (get-escrow escrow-id))
)

(define-read-only (dispute-window-open (escrow-id uint))
  (match (get-escrow escrow-id)
    e (and
         (get dispute-open e)
         (< block-height (get release-deadline e))
       )
    false
  )
)

(define-read-only (escrow-past-deadline (escrow-id uint))
  (match (get-escrow escrow-id)
    e (>= block-height (get release-deadline e))
    false
  )
)

(define-read-only (next-escrow-id)
  (var-get escrow-counter)
)

(define-read-only (get-settlement-fee-bps)
  (var-get settlement-fee-bps)
)

(define-read-only (compute-settlement-fee (amount uint))
  (/ (* amount (var-get settlement-fee-bps)) u10000)
)

;; Helpers

(define-private (net-release-amount (amount uint))
  (- amount (compute-settlement-fee amount))
)

(define-private (ref-code-ok (ref (string-ascii 64)))
  (> (len ref) u0)
)

(define-private (terms-ok (t (string-ascii 256)))
  (> (len t) u0)
)

(define-private (asset-type-ok (a (string-ascii 256)))
  (> (len a) u0)
)

;; Core operations

(define-public (open-escrow
                (ref-code (string-ascii 64))
                (terms (string-ascii 256))
                (asset-type (string-ascii 256))
                (release-window uint)
                (terms-hash uint))
  (let ((escrow-id (var-get escrow-counter))
        (opened-block block-height)
        (release-deadline (+ block-height release-window)))
    (begin
      (asserts! (ref-code-ok ref-code) err-ref-code-empty)
      (asserts! (terms-ok terms) err-terms-empty)
      (asserts! (asset-type-ok asset-type) err-asset-type-empty)
      (asserts! (> release-window u0) err-release-window-bad)
      (asserts! (> terms-hash u0) err-terms-hash-bad)

      (map-set escrows
        { escrow-id: escrow-id }
        {
          depositor: tx-sender,
          ref-code: ref-code,
          terms: terms,
          asset-type: asset-type,
          opened-block: opened-block,
          release-deadline: release-deadline,
          terms-hash: terms-hash,
          top-collateral: u0,
          lead-arbiter: none,
          dispute-open: true,
          settled: false
        }
      )

      (var-set escrow-counter (+ escrow-id u1))

      (ok escrow-id)
    )
  )
)

(define-public (post-arbiter-bond (escrow-id uint) (bond-amount uint))
  (let ((escrow (unwrap! (get-escrow escrow-id) err-escrow-not-found)))
    (begin
      (asserts! (get dispute-open escrow) err-dispute-closed)
      (asserts! (< block-height (get release-deadline escrow)) err-escrow-settled)

      (asserts! (if (is-some (get lead-arbiter escrow))
                   (> bond-amount (get top-collateral escrow))
                   (>= bond-amount (get terms-hash escrow)))
               err-terms-rejected)

      (map-set arbiter-bonds
        { escrow-id: escrow-id, arbiter: tx-sender }
        { bond-amount: bond-amount, bonded-block: block-height }
      )

      (map-set escrows
        { escrow-id: escrow-id }
        (merge escrow {
          top-collateral: bond-amount,
          lead-arbiter: (some tx-sender)
        })
      )

      (ok true)
    )
  )
)

(define-public (settle-escrow (escrow-id uint))
  (let ((escrow (unwrap! (get-escrow escrow-id) err-escrow-not-found)))
    (begin
      (asserts! (is-eq tx-sender (get depositor escrow)) err-not-depositor)
      (asserts! (get dispute-open escrow) err-dispute-closed)
      (asserts! (< block-height (get release-deadline escrow)) err-escrow-settled)

      (map-set escrows
        { escrow-id: escrow-id }
        (merge escrow {
          dispute-open: false,
          release-deadline: block-height
        })
      )

      (ok true)
    )
  )
)

(define-public (void-escrow (escrow-id uint))
  (let ((escrow (unwrap! (get-escrow escrow-id) err-escrow-not-found)))
    (begin
      (asserts! (is-eq tx-sender (get depositor escrow)) err-not-depositor)
      (asserts! (get dispute-open escrow) err-dispute-closed)
      (asserts! (is-eq (get top-collateral escrow) u0) err-terms-rejected)

      (map-set escrows
        { escrow-id: escrow-id }
        (merge escrow { dispute-open: false })
      )

      (ok true)
    )
  )
)

;; Protocol governance

(define-public (update-settlement-fee (new-fee-bps uint))
  (begin
    (asserts! (is-eq tx-sender protocol-owner) err-owner-only)
    (asserts! (<= new-fee-bps u1000) err-access-denied)
    (ok (var-set settlement-fee-bps new-fee-bps))
  )
)