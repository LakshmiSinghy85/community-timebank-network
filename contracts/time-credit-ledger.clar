;; Time Credit Ledger Contract
;; Manages time credit economy, service transactions, and credit balances

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-insufficient-balance (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-input (err u204))
(define-constant err-already-exists (err u205))
(define-constant err-invalid-status (err u206))
(define-constant err-service-not-completed (err u207))

;; Data Variables
(define-data-var transaction-count uint u0)
(define-data-var dispute-count uint u0)
(define-data-var total-credits-in-circulation uint u0)
(define-data-var seasonal-multiplier uint u100)

;; Data Maps

;; Member credit balances
(define-map credit-balances
  { member-id: principal }
  {
    earned: uint,
    spent: uint,
    balance: int,
    pending-credits: uint,
    total-transactions: uint,
    last-transaction: uint
  }
)

;; Service transactions
(define-map transactions
  { transaction-id: uint }
  {
    provider: principal,
    receiver: principal,
    service-description: (string-utf8 300),
    time-credits: uint,
    scheduled-at: uint,
    completed-at: uint,
    status: (string-ascii 20),
    provider-confirmed: bool,
    receiver-confirmed: bool,
    disputed: bool
  }
)

;; Dispute records
(define-map disputes
  { dispute-id: uint }
  {
    transaction-id: uint,
    initiator: principal,
    reason: (string-utf8 500),
    created-at: uint,
    resolved: bool,
    resolution: (string-utf8 500),
    resolved-at: uint,
    resolution-by: (optional principal)
  }
)

;; Credit transfers between members
(define-map credit-transfers
  { transfer-id: uint }
  {
    from-member: principal,
    to-member: principal,
    amount: uint,
    reason: (string-utf8 300),
    timestamp: uint,
    approved: bool
  }
)

;; Community project allocations
(define-map community-projects
  { project-id: uint }
  {
    name: (string-utf8 200),
    description: (string-utf8 500),
    total-credits-allocated: uint,
    credits-distributed: uint,
    start-date: uint,
    end-date: uint,
    active: bool
  }
)

;; Seasonal adjustments
(define-map seasonal-adjustments
  { adjustment-id: uint }
  {
    season: (string-ascii 20),
    multiplier: uint,
    start-block: uint,
    end-block: uint,
    description: (string-utf8 300),
    active: bool
  }
)

;; Service completion verification
(define-map service-verifications
  { transaction-id: uint, verifier: principal }
  {
    verified: bool,
    verification-note: (string-utf8 300),
    verified-at: uint
  }
)

;; Read-only functions

(define-read-only (get-credit-balance (member-id principal))
  (map-get? credit-balances { member-id: member-id })
)

(define-read-only (get-transaction (transaction-id uint))
  (map-get? transactions { transaction-id: transaction-id })
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-credit-transfer (transfer-id uint))
  (map-get? credit-transfers { transfer-id: transfer-id })
)

(define-read-only (get-community-project (project-id uint))
  (map-get? community-projects { project-id: project-id })
)

(define-read-only (get-seasonal-adjustment (adjustment-id uint))
  (map-get? seasonal-adjustments { adjustment-id: adjustment-id })
)

(define-read-only (get-service-verification (transaction-id uint) (verifier principal))
  (map-get? service-verifications { transaction-id: transaction-id, verifier: verifier })
)

(define-read-only (get-transaction-count)
  (ok (var-get transaction-count))
)

(define-read-only (get-total-credits-in-circulation)
  (ok (var-get total-credits-in-circulation))
)

(define-read-only (get-member-balance-summary (member-id principal))
  (match (map-get? credit-balances { member-id: member-id })
    balance-data
      (ok {
        balance: (get balance balance-data),
        earned: (get earned balance-data),
        spent: (get spent balance-data),
        pending: (get pending-credits balance-data)
      })
    (ok { balance: 0, earned: u0, spent: u0, pending: u0 })
  )
)

;; Public functions

;; Initialize member account
(define-public (initialize-account)
  (let
    (
      (member-id tx-sender)
    )
    (asserts! (is-none (map-get? credit-balances { member-id: member-id })) err-already-exists)
    (map-set credit-balances
      { member-id: member-id }
      {
        earned: u0,
        spent: u0,
        balance: 0,
        pending-credits: u0,
        total-transactions: u0,
        last-transaction: u0
      }
    )
    (ok true)
  )
)

;; Create service transaction
(define-public (create-service-transaction
    (receiver principal)
    (service-description (string-utf8 300))
    (time-credits uint)
    (scheduled-at uint)
  )
  (let
    (
      (provider tx-sender)
      (transaction-id (+ (var-get transaction-count) u1))
    )
    (asserts! (> time-credits u0) err-invalid-input)
    (asserts! (not (is-eq provider receiver)) err-invalid-input)
    (map-set transactions
      { transaction-id: transaction-id }
      {
        provider: provider,
        receiver: receiver,
        service-description: service-description,
        time-credits: time-credits,
        scheduled-at: scheduled-at,
        completed-at: u0,
        status: "scheduled",
        provider-confirmed: false,
        receiver-confirmed: false,
        disputed: false
      }
    )
    (var-set transaction-count transaction-id)
    (ok transaction-id)
  )
)

;; Confirm service completion (provider side)
(define-public (provider-confirm-completion (transaction-id uint))
  (let
    (
      (transaction-data (unwrap! (map-get? transactions { transaction-id: transaction-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get provider transaction-data)) err-unauthorized)
    (map-set transactions
      { transaction-id: transaction-id }
      (merge transaction-data {
        provider-confirmed: true,
        completed-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Confirm service receipt and complete transaction
(define-public (receiver-confirm-completion (transaction-id uint))
  (let
    (
      (transaction-data (unwrap! (map-get? transactions { transaction-id: transaction-id }) err-not-found))
      (provider (get provider transaction-data))
      (receiver (get receiver transaction-data))
      (credits (get time-credits transaction-data))
      (provider-balance (default-to 
        { earned: u0, spent: u0, balance: 0, pending-credits: u0, total-transactions: u0, last-transaction: u0 }
        (map-get? credit-balances { member-id: provider })
      ))
      (receiver-balance (default-to 
        { earned: u0, spent: u0, balance: 0, pending-credits: u0, total-transactions: u0, last-transaction: u0 }
        (map-get? credit-balances { member-id: receiver })
      ))
    )
    (asserts! (is-eq tx-sender receiver) err-unauthorized)
    (asserts! (get provider-confirmed transaction-data) err-service-not-completed)
    
    ;; Update provider balance (earned credits)
    (map-set credit-balances
      { member-id: provider }
      {
        earned: (+ (get earned provider-balance) credits),
        spent: (get spent provider-balance),
        balance: (+ (get balance provider-balance) (to-int credits)),
        pending-credits: (get pending-credits provider-balance),
        total-transactions: (+ (get total-transactions provider-balance) u1),
        last-transaction: stacks-block-height
      }
    )
    
    ;; Update receiver balance (spent credits)
    (map-set credit-balances
      { member-id: receiver }
      {
        earned: (get earned receiver-balance),
        spent: (+ (get spent receiver-balance) credits),
        balance: (- (get balance receiver-balance) (to-int credits)),
        pending-credits: (get pending-credits receiver-balance),
        total-transactions: (+ (get total-transactions receiver-balance) u1),
        last-transaction: stacks-block-height
      }
    )
    
    ;; Mark transaction as completed
    (map-set transactions
      { transaction-id: transaction-id }
      (merge transaction-data {
        receiver-confirmed: true,
        status: "completed",
        completed-at: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Create dispute
(define-public (create-dispute
    (transaction-id uint)
    (reason (string-utf8 500))
  )
  (let
    (
      (transaction-data (unwrap! (map-get? transactions { transaction-id: transaction-id }) err-not-found))
      (dispute-id (+ (var-get dispute-count) u1))
    )
    (asserts! (or 
      (is-eq tx-sender (get provider transaction-data))
      (is-eq tx-sender (get receiver transaction-data))
    ) err-unauthorized)
    (map-set disputes
      { dispute-id: dispute-id }
      {
        transaction-id: transaction-id,
        initiator: tx-sender,
        reason: reason,
        created-at: stacks-block-height,
        resolved: false,
        resolution: u"",
        resolved-at: u0,
        resolution-by: none
      }
    )
    (map-set transactions
      { transaction-id: transaction-id }
      (merge transaction-data { disputed: true })
    )
    (var-set dispute-count dispute-id)
    (ok dispute-id)
  )
)

;; Resolve dispute (owner only)
(define-public (resolve-dispute
    (dispute-id uint)
    (resolution (string-utf8 500))
  )
  (let
    (
      (dispute-data (unwrap! (map-get? disputes { dispute-id: dispute-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute-data {
        resolved: true,
        resolution: resolution,
        resolved-at: stacks-block-height,
        resolution-by: (some tx-sender)
      })
    )
    (ok true)
  )
)

;; Transfer credits between members
(define-public (transfer-credits
    (to-member principal)
    (amount uint)
    (reason (string-utf8 300))
  )
  (let
    (
      (from-member tx-sender)
      (from-balance (unwrap! (map-get? credit-balances { member-id: from-member }) err-not-found))
      (to-balance (default-to 
        { earned: u0, spent: u0, balance: 0, pending-credits: u0, total-transactions: u0, last-transaction: u0 }
        (map-get? credit-balances { member-id: to-member })
      ))
      (transfer-id (+ (var-get transaction-count) u1))
    )
    (asserts! (>= (get balance from-balance) (to-int amount)) err-insufficient-balance)
    (asserts! (not (is-eq from-member to-member)) err-invalid-input)
    
    ;; Update from-member balance
    (map-set credit-balances
      { member-id: from-member }
      (merge from-balance {
        balance: (- (get balance from-balance) (to-int amount)),
        spent: (+ (get spent from-balance) amount),
        last-transaction: stacks-block-height
      })
    )
    
    ;; Update to-member balance
    (map-set credit-balances
      { member-id: to-member }
      (merge to-balance {
        balance: (+ (get balance to-balance) (to-int amount)),
        earned: (+ (get earned to-balance) amount),
        last-transaction: stacks-block-height
      })
    )
    
    ;; Record transfer
    (map-set credit-transfers
      { transfer-id: transfer-id }
      {
        from-member: from-member,
        to-member: to-member,
        amount: amount,
        reason: reason,
        timestamp: stacks-block-height,
        approved: true
      }
    )
    
    (ok transfer-id)
  )
)

;; Create community project (owner only)
(define-public (create-community-project
    (project-id uint)
    (name (string-utf8 200))
    (description (string-utf8 500))
    (total-credits uint)
    (start-date uint)
    (end-date uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set community-projects
      { project-id: project-id }
      {
        name: name,
        description: description,
        total-credits-allocated: total-credits,
        credits-distributed: u0,
        start-date: start-date,
        end-date: end-date,
        active: true
      }
    )
    (ok project-id)
  )
)

;; Set seasonal adjustment (owner only)
(define-public (set-seasonal-adjustment
    (adjustment-id uint)
    (season (string-ascii 20))
    (multiplier uint)
    (start-block uint)
    (end-block uint)
    (description (string-utf8 300))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set seasonal-adjustments
      { adjustment-id: adjustment-id }
      {
        season: season,
        multiplier: multiplier,
        start-block: start-block,
        end-block: end-block,
        description: description,
        active: true
      }
    )
    (var-set seasonal-multiplier multiplier)
    (ok true)
  )
)

;; Cancel transaction (before completion)
(define-public (cancel-transaction (transaction-id uint))
  (let
    (
      (transaction-data (unwrap! (map-get? transactions { transaction-id: transaction-id }) err-not-found))
    )
    (asserts! (or 
      (is-eq tx-sender (get provider transaction-data))
      (is-eq tx-sender (get receiver transaction-data))
    ) err-unauthorized)
    (asserts! (is-eq (get status transaction-data) "scheduled") err-invalid-status)
    (map-set transactions
      { transaction-id: transaction-id }
      (merge transaction-data { status: "cancelled" })
    )
    (ok true)
  )
)

;; title: time-credit-ledger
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

