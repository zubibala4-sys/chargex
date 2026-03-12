;; ChargeX - Electric Vehicle Charging Ledger Smart Contract
;; A pay-per-charge blockchain-based EV charging payment system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-station-inactive (err u105))
(define-constant err-session-not-active (err u106))
(define-constant err-session-already-active (err u107))
(define-constant err-unauthorized (err u108))
(define-constant err-invalid-energy (err u109))
(define-constant err-transfer-failed (err u110))

;; Data Variables
(define-data-var station-nonce uint u0)
(define-data-var session-nonce uint u0)
(define-data-var total-stations uint u0)
(define-data-var total-sessions uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee
(define-data-var platform-earnings uint u0)

;; Data Maps

;; User balance tracking
(define-map user-balances
  principal
  {
    balance: uint,
    total-spent: uint,
    session-count: uint,
    last-activity: uint
  }
)

;; Charging station registry
(define-map charging-stations
  uint ;; station-id
  {
    owner: principal,
    rate-per-kwh: uint, ;; in micro-STX
    location: (string-ascii 64),
    is-active: bool,
    total-energy-delivered: uint,
    total-earnings: uint,
    session-count: uint,
    created-at: uint
  }
)

;; Charging session tracking
(define-map charging-sessions
  uint ;; session-id
  {
    user: principal,
    station-id: uint,
    start-time: uint,
    end-time: uint,
    energy-consumed: uint, ;; in kWh
    cost: uint,
    is-active: bool,
    payment-settled: bool
  }
)

;; Active session per user (one active session per user)
(define-map active-user-sessions
  principal
  uint ;; session-id
)

;; Station owner lookup
(define-map station-ownership
  principal
  (list 100 uint) ;; list of station IDs owned
)

;; User session history
(define-map user-session-history
  principal
  (list 200 uint) ;; list of session IDs
)

;; Read-only functions

(define-read-only (get-user-balance (user principal))
  (ok (default-to 
    { balance: u0, total-spent: u0, session-count: u0, last-activity: u0 }
    (map-get? user-balances user)))
)

(define-read-only (get-station-info (station-id uint))
  (ok (map-get? charging-stations station-id))
)

(define-read-only (get-session-info (session-id uint))
  (ok (map-get? charging-sessions session-id))
)

(define-read-only (get-active-session (user principal))
  (ok (map-get? active-user-sessions user))
)

(define-read-only (get-station-earnings (station-id uint))
  (match (map-get? charging-stations station-id)
    station (ok (get total-earnings station))
    err-not-found
  )
)

(define-read-only (get-platform-earnings)
  (ok (var-get platform-earnings))
)

(define-read-only (get-total-stations)
  (ok (var-get total-stations))
)

(define-read-only (get-total-sessions)
  (ok (var-get total-sessions))
)

(define-read-only (get-user-session-history (user principal))
  (ok (default-to (list) (map-get? user-session-history user)))
)

(define-read-only (get-station-ownership (owner principal))
  (ok (default-to (list) (map-get? station-ownership owner)))
)

;; Public functions

;; User deposits funds into their balance
(define-public (deposit-funds (amount uint))
  (let
    (
      (user tx-sender)
      (current-balance (default-to 
        { balance: u0, total-spent: u0, session-count: u0, last-activity: u0 }
        (map-get? user-balances user)))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount user (as-contract tx-sender)))
    (map-set user-balances user
      (merge current-balance {
        balance: (+ (get balance current-balance) amount),
        last-activity: stacks-block-height
      })
    )
    (ok true)
  )
)

;; User withdraws funds from their balance
(define-public (withdraw-funds (amount uint))
  (let
    (
      (user tx-sender)
      (current-balance (unwrap! (map-get? user-balances user) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get balance current-balance) amount) err-insufficient-balance)
    (try! (as-contract (stx-transfer? amount tx-sender user)))
    (map-set user-balances user
      (merge current-balance {
        balance: (- (get balance current-balance) amount),
        last-activity: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Register a new charging station
(define-public (register-station (rate-per-kwh uint) (location (string-ascii 64)))
  (let
    (
      (station-id (+ (var-get station-nonce) u1))
      (owner tx-sender)
      (current-stations (default-to (list) (map-get? station-ownership owner)))
    )
    (asserts! (> rate-per-kwh u0) err-invalid-amount)
    (map-set charging-stations station-id
      {
        owner: owner,
        rate-per-kwh: rate-per-kwh,
        location: location,
        is-active: true,
        total-energy-delivered: u0,
        total-earnings: u0,
        session-count: u0,
        created-at: stacks-block-height
      }
    )
    (map-set station-ownership owner
      (unwrap! (as-max-len? (append current-stations station-id) u100) err-invalid-amount)
    )
    (var-set station-nonce station-id)
    (var-set total-stations (+ (var-get total-stations) u1))
    (ok station-id)
  )
)

;; Update station rate
(define-public (update-station-rate (station-id uint) (new-rate uint))
  (let
    (
      (station (unwrap! (map-get? charging-stations station-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-unauthorized)
    (asserts! (> new-rate u0) err-invalid-amount)
    (map-set charging-stations station-id
      (merge station { rate-per-kwh: new-rate })
    )
    (ok true)
  )
)

;; Set station active status
(define-public (set-station-active (station-id uint) (active bool))
  (let
    (
      (station (unwrap! (map-get? charging-stations station-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-unauthorized)
    (map-set charging-stations station-id
      (merge station { is-active: active })
    )
    (ok true)
  )
)

;; Start a charging session
(define-public (start-charging-session (station-id uint))
  (let
    (
      (user tx-sender)
      (station (unwrap! (map-get? charging-stations station-id) err-not-found))
      (user-balance (unwrap! (map-get? user-balances user) err-insufficient-balance))
      (session-id (+ (var-get session-nonce) u1))
      (existing-session (map-get? active-user-sessions user))
    )
    (asserts! (is-none existing-session) err-session-already-active)
    (asserts! (get is-active station) err-station-inactive)
    (asserts! (> (get balance user-balance) u0) err-insufficient-balance)
    (map-set charging-sessions session-id
      {
        user: user,
        station-id: station-id,
        start-time: stacks-block-height,
        end-time: u0,
        energy-consumed: u0,
        cost: u0,
        is-active: true,
        payment-settled: false
      }
    )
    (map-set active-user-sessions user session-id)
    (var-set session-nonce session-id)
    (var-set total-sessions (+ (var-get total-sessions) u1))
    (ok session-id)
  )
)

;; Stop a charging session and process payment
(define-public (stop-charging-session (session-id uint) (energy-kwh uint))
  (let
    (
      (user tx-sender)
      (session (unwrap! (map-get? charging-sessions session-id) err-not-found))
      (station (unwrap! (map-get? charging-stations (get station-id session)) err-not-found))
      (user-balance (unwrap! (map-get? user-balances user) err-insufficient-balance))
      (cost (* energy-kwh (get rate-per-kwh station)))
      (platform-fee (/ (* cost (var-get platform-fee-percentage)) u100))
      (station-revenue (- cost platform-fee))
      (current-history (default-to (list) (map-get? user-session-history user)))
    )
    (asserts! (is-eq user (get user session)) err-unauthorized)
    (asserts! (get is-active session) err-session-not-active)
    (asserts! (> energy-kwh u0) err-invalid-energy)
    (asserts! (>= (get balance user-balance) cost) err-insufficient-balance)
    
    ;; Update user balance
    (map-set user-balances user
      (merge user-balance {
        balance: (- (get balance user-balance) cost),
        total-spent: (+ (get total-spent user-balance) cost),
        session-count: (+ (get session-count user-balance) u1),
        last-activity: stacks-block-height
      })
    )
    
    ;; Update station data
    (map-set charging-stations (get station-id session)
      (merge station {
        total-energy-delivered: (+ (get total-energy-delivered station) energy-kwh),
        total-earnings: (+ (get total-earnings station) station-revenue),
        session-count: (+ (get session-count station) u1)
      })
    )
    
    ;; Update session
    (map-set charging-sessions session-id
      (merge session {
        end-time: stacks-block-height,
        energy-consumed: energy-kwh,
        cost: cost,
        is-active: false,
        payment-settled: true
      })
    )
    
    ;; Update platform earnings
    (var-set platform-earnings (+ (var-get platform-earnings) platform-fee))
    
    ;; Clear active session
    (map-delete active-user-sessions user)
    
    ;; Add to user history
    (map-set user-session-history user
      (unwrap! (as-max-len? (append current-history session-id) u200) err-invalid-amount)
    )
    
    (ok cost)
  )
)

;; Station owner withdraws earnings
(define-public (withdraw-station-earnings (station-id uint))
  (let
    (
      (station (unwrap! (map-get? charging-stations station-id) err-not-found))
      (owner tx-sender)
      (earnings (get total-earnings station))
    )
    (asserts! (is-eq owner (get owner station)) err-unauthorized)
    (asserts! (> earnings u0) err-insufficient-balance)
    (try! (as-contract (stx-transfer? earnings tx-sender owner)))
    (map-set charging-stations station-id
      (merge station { total-earnings: u0 })
    )
    (ok earnings)
  )
)

;; Contract owner withdraws platform fees
(define-public (withdraw-platform-earnings)
  (let
    (
      (earnings (var-get platform-earnings))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> earnings u0) err-insufficient-balance)
    (try! (as-contract (stx-transfer? earnings tx-sender contract-owner)))
    (var-set platform-earnings u0)
    (ok earnings)
  )
)

;; Update platform fee (contract owner only)
(define-public (set-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percentage u10) err-invalid-amount) ;; Max 10%
    (var-set platform-fee-percentage new-fee-percentage)
    (ok true)
  )
)

;; title: chargex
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

