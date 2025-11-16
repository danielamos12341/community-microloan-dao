;; Community Micro-Loan DAO
;; A decentralized system for pooling funds and issuing micro-loans through community voting

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-proposal-not-found (err u105))
(define-constant err-voting-ended (err u106))
(define-constant err-voting-active (err u107))
(define-constant err-already-voted (err u108))
(define-constant err-not-approved (err u109))
(define-constant err-loan-not-found (err u110))
(define-constant err-loan-already-disbursed (err u111))
(define-constant err-unauthorized (err u112))
(define-constant err-loan-not-active (err u113))
(define-constant err-invalid-repayment (err u114))
(define-constant err-has-active-loan (err u115))
(define-constant err-proposal-exists (err u116))
(define-constant err-invalid-duration (err u117))
(define-constant err-pool-insufficient (err u118))

(define-constant min-deposit u1000000) ;; 1 STX minimum
(define-constant min-loan-amount u500000) ;; 0.5 STX minimum
(define-constant max-loan-amount u50000000) ;; 50 STX maximum
(define-constant voting-period u144) ;; ~144 blocks = ~24 hours
(define-constant min-approval-percentage u51) ;; 51% approval required
(define-constant max-loan-duration u4320) ;; ~30 days in blocks
(define-constant interest-rate-basis-points u500) ;; 5% interest

;; Data Variables
(define-data-var total-pool-balance uint u0)
(define-data-var total-members uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var loan-counter uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map members
  principal
  {
    balance: uint,
    join-height: uint,
    total-votes-cast: uint,
    active-loan-id: (optional uint),
    reputation-score: uint
  }
)

(define-map proposals
  uint
  {
    proposer: principal,
    loan-amount: uint,
    repayment-period: uint,
    interest-rate: uint,
    purpose-hash: (buff 32),
    created-at: uint,
    voting-ends-at: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    status: (string-ascii 20),
    executed: bool
  }
)

(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint }
)

(define-map loans
  uint
  {
    borrower: principal,
    principal-amount: uint,
    interest-amount: uint,
    total-repayment: uint,
    amount-repaid: uint,
    disbursed-at: uint,
    due-at: uint,
    status: (string-ascii 20),
    proposal-id: uint
  }
)

(define-map member-loan-history
  { member: principal, loan-id: uint }
  { repaid: bool, default: bool }
)

;; Private Functions
(define-private (calculate-interest (amount uint) (rate uint))
  (/ (* amount rate) u10000)
)

(define-private (calculate-voting-power (member-balance uint))
  (if (>= member-balance min-deposit)
    u1
    u0
  )
)

(define-private (is-member (account principal))
  (is-some (map-get? members account))
)

(define-private (get-member-balance (account principal))
  (default-to u0
    (get balance (map-get? members account))
  )
)

(define-private (has-active-loan (account principal))
  (is-some
    (get active-loan-id (map-get? members account))
  )
)

;; Read-Only Functions
(define-read-only (get-member-info (account principal))
  (map-get? members account)
)

(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-loan-status (loan-id uint))
  (map-get? loans loan-id)
)

(define-read-only (get-pool-balance)
  (ok (var-get total-pool-balance))
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-voting-power (account principal))
  (ok (calculate-voting-power (get-member-balance account)))
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? proposal-votes { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (get-proposal-count)
  (ok (var-get proposal-counter))
)

(define-read-only (get-loan-count)
  (ok (var-get loan-counter))
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

(define-read-only (calculate-loan-interest (amount uint))
  (ok (calculate-interest amount interest-rate-basis-points))
)

;; Public Functions

;; Join DAO by depositing funds
(define-public (join-dao (deposit-amount uint))
  (let
    (
      (sender tx-sender)
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (not (is-member sender)) err-already-member)
    (asserts! (>= deposit-amount min-deposit) err-invalid-amount)
    
    ;; Transfer funds from sender to contract
    (try! (stx-transfer? deposit-amount sender (as-contract tx-sender)))
    
    ;; Register member
    (map-set members sender {
      balance: deposit-amount,
      join-height: burn-block-height,
      total-votes-cast: u0,
      active-loan-id: none,
      reputation-score: u100
    })
    
    ;; Update pool balance and member count
    (var-set total-pool-balance (+ (var-get total-pool-balance) deposit-amount))
    (var-set total-members (+ (var-get total-members) u1))
    
    (ok true)
  )
)

;; Propose a new loan
(define-public (propose-loan (loan-amount uint) (repayment-period uint) (purpose-hash (buff 32)))
  (let
    (
      (sender tx-sender)
      (proposal-id (+ (var-get proposal-counter) u1))
      (member-data (unwrap! (map-get? members sender) err-not-member))
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (is-member sender) err-not-member)
    (asserts! (not (has-active-loan sender)) err-has-active-loan)
    (asserts! (>= loan-amount min-loan-amount) err-invalid-amount)
    (asserts! (<= loan-amount max-loan-amount) err-invalid-amount)
    (asserts! (<= loan-amount (var-get total-pool-balance)) err-pool-insufficient)
    (asserts! (> repayment-period u0) err-invalid-duration)
    (asserts! (<= repayment-period max-loan-duration) err-invalid-duration)
    
    ;; Create proposal
    (map-set proposals proposal-id {
      proposer: sender,
      loan-amount: loan-amount,
      repayment-period: repayment-period,
      interest-rate: interest-rate-basis-points,
      purpose-hash: purpose-hash,
      created-at: burn-block-height,
      voting-ends-at: (+ burn-block-height voting-period),
      votes-for: u0,
      votes-against: u0,
      total-voters: u0,
      status: "active",
      executed: false
    })
    
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let
    (
      (sender tx-sender)
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (member-data (unwrap! (map-get? members sender) err-not-member))
      (voting-power (calculate-voting-power (get balance member-data)))
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (is-member sender) err-not-member)
    (asserts! (not (is-eq sender (get proposer proposal))) err-unauthorized)
    (asserts! (is-eq (get status proposal) "active") err-voting-ended)
    (asserts! (<= burn-block-height (get voting-ends-at proposal)) err-voting-ended)
    (asserts! (not (has-voted proposal-id sender)) err-already-voted)
    (asserts! (> voting-power u0) err-invalid-amount)
    
    ;; Record vote
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: sender }
      { vote: vote-for, weight: voting-power }
    )
    
    ;; Update proposal vote counts
    (map-set proposals proposal-id
      (merge proposal {
        votes-for: (if vote-for (+ (get votes-for proposal) voting-power) (get votes-for proposal)),
        votes-against: (if vote-for (get votes-against proposal) (+ (get votes-against proposal) voting-power)),
        total-voters: (+ (get total-voters proposal) u1)
      })
    )
    
    ;; Update member vote count
    (map-set members sender
      (merge member-data {
        total-votes-cast: (+ (get total-votes-cast member-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Finalize proposal and disburse loan if approved
(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
      (approval-percentage (if (> total-votes u0)
        (/ (* (get votes-for proposal) u100) total-votes)
        u0
      ))
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (is-eq (get status proposal) "active") err-voting-ended)
    (asserts! (> burn-block-height (get voting-ends-at proposal)) err-voting-active)
    (asserts! (not (get executed proposal)) err-loan-already-disbursed)
    
    (if (>= approval-percentage min-approval-percentage)
      (begin
        ;; Approved
        (map-set proposals proposal-id (merge proposal { status: "approved", executed: true }))
        (try! (disburse-loan-internal proposal-id))
        (ok true)
      )
      (begin
        ;; Rejected
        (map-set proposals proposal-id (merge proposal { status: "rejected", executed: true }))
        (ok false)
      )
    )
  )
)

;; Internal function to disburse loan
(define-private (disburse-loan-internal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (borrower (get proposer proposal))
      (loan-amount (get loan-amount proposal))
      (interest (calculate-interest loan-amount (get interest-rate proposal)))
      (total-repayment (+ loan-amount interest))
      (loan-id (+ (var-get loan-counter) u1))
      (member-data (unwrap! (map-get? members borrower) err-not-member))
    )
    (asserts! (<= loan-amount (var-get total-pool-balance)) err-insufficient-funds)
    
    ;; Transfer loan to borrower
    (try! (as-contract (stx-transfer? loan-amount tx-sender borrower)))
    
    ;; Create loan record
    (map-set loans loan-id {
      borrower: borrower,
      principal-amount: loan-amount,
      interest-amount: interest,
      total-repayment: total-repayment,
      amount-repaid: u0,
      disbursed-at: burn-block-height,
      due-at: (+ burn-block-height (get repayment-period proposal)),
      status: "active",
      proposal-id: proposal-id
    })
    
    ;; Update member with active loan
    (map-set members borrower
      (merge member-data { active-loan-id: (some loan-id) })
    )
    
    ;; Update pool balance
    (var-set total-pool-balance (- (var-get total-pool-balance) loan-amount))
    (var-set loan-counter loan-id)
    
    (ok loan-id)
  )
)

;; Repay loan
(define-public (repay-loan (loan-id uint) (repayment-amount uint))
  (let
    (
      (sender tx-sender)
      (loan (unwrap! (map-get? loans loan-id) err-loan-not-found))
      (remaining-balance (- (get total-repayment loan) (get amount-repaid loan)))
      (member-data (unwrap! (map-get? members sender) err-not-member))
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (is-eq sender (get borrower loan)) err-unauthorized)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (> repayment-amount u0) err-invalid-amount)
    (asserts! (<= repayment-amount remaining-balance) err-invalid-repayment)
    
    ;; Transfer repayment to contract
    (try! (stx-transfer? repayment-amount sender (as-contract tx-sender)))
    
    (let
      (
        (new-amount-repaid (+ (get amount-repaid loan) repayment-amount))
        (is-fully-repaid (>= new-amount-repaid (get total-repayment loan)))
      )
      ;; Update loan record
      (map-set loans loan-id
        (merge loan {
          amount-repaid: new-amount-repaid,
          status: (if is-fully-repaid "repaid" "active")
        })
      )
      
      ;; Update pool balance
      (var-set total-pool-balance (+ (var-get total-pool-balance) repayment-amount))
      
      ;; If fully repaid, clear active loan from member
      (if is-fully-repaid
        (begin
          (map-set members sender
            (merge member-data {
              active-loan-id: none,
              reputation-score: (+ (get reputation-score member-data) u10)
            })
          )
          (map-set member-loan-history
            { member: sender, loan-id: loan-id }
            { repaid: true, default: false }
          )
        )
        true
      )
      
      (ok is-fully-repaid)
    )
  )
)

;; Withdraw funds from pool
(define-public (withdraw-funds (withdrawal-amount uint))
  (let
    (
      (sender tx-sender)
      (member-data (unwrap! (map-get? members sender) err-not-member))
      (member-balance (get balance member-data))
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (is-member sender) err-not-member)
    (asserts! (not (has-active-loan sender)) err-has-active-loan)
    (asserts! (> withdrawal-amount u0) err-invalid-amount)
    (asserts! (<= withdrawal-amount member-balance) err-insufficient-funds)
    
    ;; Transfer funds to member
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender sender)))
    
    (let
      (
        (new-balance (- member-balance withdrawal-amount))
      )
      (if (is-eq new-balance u0)
        (begin
          ;; Remove member if balance is zero
          (map-delete members sender)
          (var-set total-members (- (var-get total-members) u1))
        )
        (begin
          ;; Update member balance
          (map-set members sender (merge member-data { balance: new-balance }))
        )
      )
      
      ;; Update pool balance
      (var-set total-pool-balance (- (var-get total-pool-balance) withdrawal-amount))
      (ok true)
    )
  )
)

;; Add funds to existing membership
(define-public (add-funds (deposit-amount uint))
  (let
    (
      (sender tx-sender)
      (member-data (unwrap! (map-get? members sender) err-not-member))
    )
    (asserts! (not (var-get contract-paused)) (err u119))
    (asserts! (is-member sender) err-not-member)
    (asserts! (> deposit-amount u0) err-invalid-amount)
    
    ;; Transfer funds to contract
    (try! (stx-transfer? deposit-amount sender (as-contract tx-sender)))
    
    ;; Update member balance
    (map-set members sender
      (merge member-data {
        balance: (+ (get balance member-data) deposit-amount)
      })
    )
    
    ;; Update pool balance
    (var-set total-pool-balance (+ (var-get total-pool-balance) deposit-amount))
    (ok true)
  )
)

;; Emergency pause (owner only)
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; title: microloan-pool
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

