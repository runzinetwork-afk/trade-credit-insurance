;; Trade Credit Insurance Claims Processor Contract
;; Advanced claims processing, payout calculations, and dispute resolution

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_CLAIM (err u201))
(define-constant ERR_CLAIM_EXPIRED (err u202))
(define-constant ERR_POLICY_NOT_ACTIVE (err u203))
(define-constant ERR_CLAIM_ALREADY_EXISTS (err u204))
(define-constant ERR_INVALID_AMOUNT (err u205))
(define-constant ERR_CLAIM_NOT_PENDING (err u206))
(define-constant ERR_INSUFFICIENT_FUNDS (err u207))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u208))
(define-constant ERR_DISPUTE_PERIOD_EXPIRED (err u209))

;; Claim Status Constants
(define-constant CLAIM_STATUS_PENDING u0)
(define-constant CLAIM_STATUS_APPROVED u1)
(define-constant CLAIM_STATUS_REJECTED u2)
(define-constant CLAIM_STATUS_DISPUTED u3)
(define-constant CLAIM_STATUS_PAID u4)

;; Policy Status Constants (from insurance-core)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_CLAIMED u4)

;; Configuration Constants
(define-constant MAX_CLAIM_PERCENTAGE u10000) ;; 100% of coverage (10000/10000)
(define-constant CLAIM_PROCESSING_PERIOD u144) ;; ~24 hours (144 blocks)
(define-constant DISPUTE_PERIOD u1008) ;; ~7 days (1008 blocks)
(define-constant AUTO_APPROVAL_THRESHOLD u50000) ;; Auto-approve claims under 0.05 STX
(define-constant CLAIMS_PROCESSOR_FEE u200) ;; 2% processing fee (200/10000)

;; Data Variables
(define-data-var next-claim-id uint u1)
(define-data-var total-claims-processed uint u0)
(define-data-var total-payouts-made uint u0)
(define-data-var processor-paused bool false)

;; Data Maps
(define-map claims
    uint ;; claim-id
    {
        policy-id: uint,
        claimant: principal,
        claim-amount: uint,
        claim-reason: (string-ascii 200),
        submitted-at: uint,
        processed-at: (optional uint),
        status: uint,
        evidence-hash: (optional (buff 32)),
        reviewer: (optional principal)
    }
)

(define-map claim-evidence
    uint ;; claim-id
    {
        documents: (list 10 (string-ascii 100)),
        witness-statements: (list 5 (string-ascii 500)),
        payment-proofs: (list 5 (string-ascii 100)),
        communication-logs: (list 10 (string-ascii 300))
    }
)

(define-map disputes
    uint ;; claim-id
    {
        disputer: principal,
        dispute-reason: (string-ascii 300),
        submitted-at: uint,
        resolved-at: (optional uint),
        resolution: (optional (string-ascii 500)),
        resolver: (optional principal)
    }
)

(define-map policy-claims
    uint ;; policy-id
    (list 20 uint) ;; list of claim IDs
)

(define-map claim-payouts
    uint ;; claim-id
    {
        gross-amount: uint,
        processing-fee: uint,
        net-amount: uint,
        paid-at: uint,
        recipient: principal
    }
)

(define-map authorized-reviewers
    principal ;; reviewer address
    {
        active: bool,
        cases-reviewed: uint,
        approval-rate: uint,
        specialized-areas: (list 5 (string-ascii 50))
    }
)

;; Private Functions

(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-reviewer)
    (match (map-get? authorized-reviewers tx-sender)
        reviewer (get active reviewer)
        false
    )
)

(define-private (calculate-processing-fee (amount uint))
    (/ (* amount CLAIMS_PROCESSOR_FEE) u10000)
)

(define-private (is-valid-claim-amount (claim-amount uint) (coverage-amount uint))
    (and (> claim-amount u0) (<= claim-amount coverage-amount))
)

(define-private (update-policy-claims (policy-id uint) (claim-id uint))
    (let ((current-claims (default-to (list) (map-get? policy-claims policy-id))))
        (begin
            (map-set policy-claims policy-id (unwrap! (as-max-len? (append current-claims claim-id) u20) (err u999)))
            (ok true)
        )
    )
)

(define-private (get-policy-info (policy-id uint))
    (contract-call? .insurance-core get-policy-info policy-id)
)

(define-private (update-policy-status (policy-id uint) (new-status uint))
    (contract-call? .insurance-core update-policy-status policy-id new-status)
)

(define-private (is-policy-active (policy-id uint))
    (contract-call? .insurance-core is-policy-active policy-id)
)

;; Public Functions

;; Submit insurance claim
(define-public (submit-claim (policy-id uint) (claim-amount uint) (claim-reason (string-ascii 200)))
    (let (
        (claim-id (var-get next-claim-id))
        (policy-info (unwrap! (get-policy-info policy-id) ERR_INVALID_CLAIM))
        (coverage-amount (get coverage-amount policy-info))
        (policy-seller (get seller policy-info))
    )
        ;; Validation checks
        (asserts! (not (var-get processor-paused)) (err u210))
        (asserts! (is-eq tx-sender policy-seller) ERR_UNAUTHORIZED)
        ;; Policy active check is done by verifying policy exists and has active status
        (asserts! (is-eq (get status policy-info) STATUS_ACTIVE) ERR_POLICY_NOT_ACTIVE)
        (asserts! (is-valid-claim-amount claim-amount coverage-amount) ERR_INVALID_AMOUNT)
        
        ;; Check if policy already has a pending/approved claim
        (let ((existing-claims (default-to (list) (map-get? policy-claims policy-id))))
            (asserts! (is-eq (len existing-claims) u0) ERR_CLAIM_ALREADY_EXISTS)
        )
        
        ;; Create the claim
        (map-set claims claim-id {
            policy-id: policy-id,
            claimant: tx-sender,
            claim-amount: claim-amount,
            claim-reason: claim-reason,
            submitted-at: stacks-block-height,
            processed-at: none,
            status: CLAIM_STATUS_PENDING,
            evidence-hash: none,
            reviewer: none
        })
        
        ;; Update tracking
        (unwrap! (update-policy-claims policy-id claim-id) (err u998))
        (var-set next-claim-id (+ claim-id u1))
        
        ;; Auto-approve small claims
        (if (<= claim-amount AUTO_APPROVAL_THRESHOLD)
            (begin
                (unwrap! (approve-claim claim-id none) (err u997))
                (ok claim-id)
            )
            (ok claim-id)
        )
    )
)

;; Process claim (approve or reject)
(define-public (process-claim (claim-id uint) (approved bool) (review-notes (optional (string-ascii 500))))
    (let (
        (claim (unwrap! (map-get? claims claim-id) ERR_INVALID_CLAIM))
        (new-status (if approved CLAIM_STATUS_APPROVED CLAIM_STATUS_REJECTED))
    )
        ;; Validation checks
        (asserts! (not (var-get processor-paused)) (err u210))
        (asserts! (or (is-contract-owner) (is-authorized-reviewer)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status claim) CLAIM_STATUS_PENDING) ERR_CLAIM_NOT_PENDING)
        
        ;; Update claim status
        (map-set claims claim-id (merge claim {
            status: new-status,
            processed-at: (some stacks-block-height),
            reviewer: (some tx-sender)
        }))
        
        ;; If approved, initiate payout
        (if approved
            (begin
                (unwrap! (approve-claim claim-id review-notes) (err u996))
                (ok true)
            )
            (ok true)
        )
    )
)

;; Approve claim and process payout
(define-public (approve-claim (claim-id uint) (review-notes (optional (string-ascii 500))))
    (let (
        (claim (unwrap! (map-get? claims claim-id) ERR_INVALID_CLAIM))
        (policy-id (get policy-id claim))
        (claim-amount (get claim-amount claim))
        (processing-fee (calculate-processing-fee claim-amount))
        (net-payout (- claim-amount processing-fee))
        (claimant (get claimant claim))
    )
        ;; Validation checks
        (asserts! (not (var-get processor-paused)) (err u210))
        (asserts! (or (is-contract-owner) (is-authorized-reviewer) (is-eq tx-sender (as-contract tx-sender))) ERR_UNAUTHORIZED)
        (asserts! (or (is-eq (get status claim) CLAIM_STATUS_PENDING) (is-eq (get status claim) CLAIM_STATUS_APPROVED)) ERR_CLAIM_ALREADY_PROCESSED)
        
        ;; Transfer payout to claimant
        (try! (as-contract (stx-transfer? net-payout tx-sender claimant)))
        
        ;; Record payout details
        (map-set claim-payouts claim-id {
            gross-amount: claim-amount,
            processing-fee: processing-fee,
            net-amount: net-payout,
            paid-at: stacks-block-height,
            recipient: claimant
        })
        
        ;; Update claim status
        (map-set claims claim-id (merge claim {
            status: CLAIM_STATUS_PAID,
            processed-at: (some stacks-block-height)
        }))
        
        ;; Update policy status to claimed
        (try! (update-policy-status policy-id STATUS_CLAIMED))
        
        ;; Update counters
        (var-set total-claims-processed (+ (var-get total-claims-processed) u1))
        (var-set total-payouts-made (+ (var-get total-payouts-made) net-payout))
        
        (ok net-payout)
    )
)

;; Submit evidence for claim
(define-public (submit-evidence (claim-id uint) (documents (list 10 (string-ascii 100))) (witness-statements (list 5 (string-ascii 500))))
    (let (
        (claim (unwrap! (map-get? claims claim-id) ERR_INVALID_CLAIM))
    )
        ;; Validation checks
        (asserts! (not (var-get processor-paused)) (err u210))
        (asserts! (is-eq tx-sender (get claimant claim)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status claim) CLAIM_STATUS_PENDING) ERR_CLAIM_NOT_PENDING)
        
        ;; Store evidence
        (map-set claim-evidence claim-id {
            documents: documents,
            witness-statements: witness-statements,
            payment-proofs: (list),
            communication-logs: (list)
        })
        
        (ok true)
    )
)

;; Dispute claim decision
(define-public (dispute-claim (claim-id uint) (dispute-reason (string-ascii 300)))
    (let (
        (claim (unwrap! (map-get? claims claim-id) ERR_INVALID_CLAIM))
        (policy-info (unwrap! (get-policy-info (get policy-id claim)) ERR_INVALID_CLAIM))
        (buyer (get buyer policy-info))
    )
        ;; Validation checks
        (asserts! (not (var-get processor-paused)) (err u210))
        (asserts! (is-eq tx-sender buyer) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status claim) CLAIM_STATUS_APPROVED) ERR_CLAIM_NOT_PENDING)
        
        ;; Check dispute period
        (asserts! (< (- stacks-block-height (unwrap! (get processed-at claim) ERR_CLAIM_NOT_PENDING)) DISPUTE_PERIOD) ERR_DISPUTE_PERIOD_EXPIRED)
        
        ;; Create dispute
        (map-set disputes claim-id {
            disputer: tx-sender,
            dispute-reason: dispute-reason,
            submitted-at: stacks-block-height,
            resolved-at: none,
            resolution: none,
            resolver: none
        })
        
        ;; Update claim status
        (map-set claims claim-id (merge claim {
            status: CLAIM_STATUS_DISPUTED
        }))
        
        (ok true)
    )
)

;; Read-only functions

;; Get claim information
(define-read-only (get-claim-info (claim-id uint))
    (map-get? claims claim-id)
)

;; Get claims for a policy
(define-read-only (get-policy-claims (policy-id uint))
    (default-to (list) (map-get? policy-claims policy-id))
)

;; Get claim evidence
(define-read-only (get-claim-evidence (claim-id uint))
    (map-get? claim-evidence claim-id)
)

;; Get dispute information
(define-read-only (get-dispute-info (claim-id uint))
    (map-get? disputes claim-id)
)

;; Get payout information
(define-read-only (get-payout-info (claim-id uint))
    (map-get? claim-payouts claim-id)
)

;; Get processor statistics
(define-read-only (get-processor-stats)
    {
        total-claims: (var-get total-claims-processed),
        total-payouts: (var-get total-payouts-made),
        next-claim-id: (var-get next-claim-id),
        processor-paused: (var-get processor-paused)
    }
)

;; Check if claim can be disputed
(define-read-only (can-dispute-claim (claim-id uint))
    (match (map-get? claims claim-id)
        claim (and
            (is-eq (get status claim) CLAIM_STATUS_APPROVED)
            (match (get processed-at claim)
                processed-time (< (- stacks-block-height processed-time) DISPUTE_PERIOD)
                false
            )
        )
        false
    )
)

;; Admin functions

;; Add authorized reviewer
(define-public (add-reviewer (reviewer principal) (specialized-areas (list 5 (string-ascii 50))))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (map-set authorized-reviewers reviewer {
            active: true,
            cases-reviewed: u0,
            approval-rate: u0,
            specialized-areas: specialized-areas
        })
        (ok true)
    )
)

;; Pause/unpause processor
(define-public (set-processor-paused (paused bool))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (var-set processor-paused paused)
        (ok true)
    )
)

;; Emergency withdraw
(define-public (emergency-withdraw (amount uint))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER))
    )
)
