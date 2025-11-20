;; Alchemy Exchange Protocol
;; Transmutes alternative assets into transaction fuel through alchemical conversion

;; Constants
(define-constant grand-alchemist tx-sender)
(define-constant err-alchemist-only (err u100))
(define-constant err-invalid-reagent (err u101))
(define-constant err-insufficient-essence (err u102))
(define-constant err-invalid-quantity (err u103))
(define-constant err-reagent-not-transmutable (err u104))
(define-constant err-transmuter-not-certified (err u105))
(define-constant err-seal-already-used (err u106))
(define-constant err-formula-expired (err u107))
(define-constant err-invalid-conversion-ratio (err u108))

;; Data Variables
(define-data-var laboratory-sealed bool false)
(define-data-var transmutation-levy-basis uint u50) ;; 0.5% (basis points)
(define-data-var min-transmuter-bond uint u1000000) ;; 1 STX minimum

;; Data Maps
(define-map transmutable-reagents 
  principal 
  {
    alchemically-active: bool,
    essence-ratio: uint, ;; Rate: reagent amount per 1 STX
    precision-level: uint,
    daily-transmutation-cap: uint,
    todays-transmutations: uint,
    last-cycle-reset: uint
  }
)

(define-map certified-transmuters 
  principal 
  {
    certification-valid: bool,
    bonded-essence: uint,
    successful-transmutations: uint,
    mastery-score: uint
  }
)

(define-map practitioner-seals principal uint)

(define-map transmutation-chronicles
  {practitioner: principal, seal: uint}
  {
    reagent: principal,
    quantity: uint,
    essence-yield: uint,
    transmuter: principal,
    chronicle-height: uint,
    transmutation-complete: bool
  }
)

(define-map reagent-vaults principal uint)

;; Read-only functions
(define-read-only (is-laboratory-sealed)
  (var-get laboratory-sealed)
)

(define-read-only (get-transmutation-levy)
  (var-get transmutation-levy-basis)
)

(define-read-only (get-reagent-properties (reagent principal))
  (map-get? transmutable-reagents reagent)
)

(define-read-only (get-transmuter-credentials (transmuter principal))
  (map-get? certified-transmuters transmuter)
)

(define-read-only (get-practitioner-seal (practitioner principal))
  (default-to u0 (map-get? practitioner-seals practitioner))
)

(define-read-only (get-chronicle (practitioner principal) (seal uint))
  (map-get? transmutation-chronicles {practitioner: practitioner, seal: seal})
)

(define-read-only (get-reagent-vault-holdings (reagent principal))
  (default-to u0 (map-get? reagent-vaults reagent))
)

(define-read-only (calculate-essence-yield (reagent principal) (quantity uint))
  (let (
    (reagent-properties (unwrap! (map-get? transmutable-reagents reagent) err-reagent-not-transmutable))
  )
    (ok (/ (* quantity u1000000) (get essence-ratio reagent-properties)))
  )
)

(define-read-only (calculate-levy (essence-amount uint))
  (ok (/ (* essence-amount (var-get transmutation-levy-basis)) u10000))
)

(define-read-only (is-reagent-transmutable (reagent principal))
  (match (map-get? transmutable-reagents reagent)
    reagent-properties (get alchemically-active reagent-properties)
    false
  )
)

;; Private functions
(define-private (reset-transmutation-cycle-if-needed (reagent principal) (reagent-properties {alchemically-active: bool, essence-ratio: uint, precision-level: uint, daily-transmutation-cap: uint, todays-transmutations: uint, last-cycle-reset: uint}))
  (let (
    (current-cycle (/ block-height u144)) ;; ~144 blocks per day
    (last-reset-cycle (/ (get last-cycle-reset reagent-properties) u144))
  )
    (if (> current-cycle last-reset-cycle)
      (merge reagent-properties {todays-transmutations: u0, last-cycle-reset: block-height})
      reagent-properties
    )
  )
)

;; Admin functions
(define-public (seal-laboratory (seal bool))
  (begin
    (asserts! (is-eq tx-sender grand-alchemist) err-alchemist-only)
    (ok (var-set laboratory-sealed seal))
  )
)

(define-public (adjust-transmutation-levy (new-levy uint))
  (begin
    (asserts! (is-eq tx-sender grand-alchemist) err-alchemist-only)
    (asserts! (<= new-levy u1000) err-invalid-quantity) ;; Max 10%
    (ok (var-set transmutation-levy-basis new-levy))
  )
)

(define-public (register-transmutable-reagent (reagent principal) (essence-ratio uint) (precision-level uint) (daily-transmutation-cap uint))
  (begin
    (asserts! (is-eq tx-sender grand-alchemist) err-alchemist-only)
    (asserts! (> essence-ratio u0) err-invalid-conversion-ratio)
    (ok (map-set transmutable-reagents reagent {
      alchemically-active: true,
      essence-ratio: essence-ratio,
      precision-level: precision-level,
      daily-transmutation-cap: daily-transmutation-cap,
      todays-transmutations: u0,
      last-cycle-reset: block-height
    }))
  )
)

(define-public (revise-essence-ratio (reagent principal) (new-ratio uint))
  (let (
    (reagent-properties (unwrap! (map-get? transmutable-reagents reagent) err-invalid-reagent))
  )
    (asserts! (is-eq tx-sender grand-alchemist) err-alchemist-only)
    (asserts! (> new-ratio u0) err-invalid-conversion-ratio)
    (ok (map-set transmutable-reagents reagent (merge reagent-properties {essence-ratio: new-ratio})))
  )
)

(define-public (toggle-reagent-activity (reagent principal) (alchemically-active bool))
  (let (
    (reagent-properties (unwrap! (map-get? transmutable-reagents reagent) err-invalid-reagent))
  )
    (asserts! (is-eq tx-sender grand-alchemist) err-alchemist-only)
    (ok (map-set transmutable-reagents reagent (merge reagent-properties {alchemically-active: alchemically-active})))
  )
)

;; Transmuter management
(define-public (obtain-transmuter-certification)
  (let (
    (bond-quantity (var-get min-transmuter-bond))
  )
    (asserts! (not (var-get laboratory-sealed)) err-alchemist-only)
    (try! (stx-transfer? bond-quantity tx-sender (as-contract tx-sender)))
    (ok (map-set certified-transmuters tx-sender {
      certification-valid: true,
      bonded-essence: bond-quantity,
      successful-transmutations: u0,
      mastery-score: u100
    }))
  )
)

(define-public (revoke-transmuter-certification)
  (let (
    (transmuter-credentials (unwrap! (map-get? certified-transmuters tx-sender) err-transmuter-not-certified))
  )
    (try! (as-contract (stx-transfer? (get bonded-essence transmuter-credentials) tx-sender tx-sender)))
    (ok (map-delete certified-transmuters tx-sender))
  )
)

;; Core functionality
(define-public (transmute-reagent-to-fuel (reagent principal) (quantity uint) (seal uint) (formula-expiry uint))
  (let (
    (reagent-properties (unwrap! (map-get? transmutable-reagents reagent) err-reagent-not-transmutable))
    (refreshed-properties (reset-transmutation-cycle-if-needed reagent reagent-properties))
    (current-seal (get-practitioner-seal tx-sender))
    (essence-yield (unwrap! (calculate-essence-yield reagent quantity) err-invalid-quantity))
    (levy (unwrap! (calculate-levy essence-yield) err-invalid-quantity))
  )
    (asserts! (not (var-get laboratory-sealed)) err-alchemist-only)
    (asserts! (get alchemically-active refreshed-properties) err-reagent-not-transmutable)
    (asserts! (is-eq seal current-seal) err-seal-already-used)
    (asserts! (> formula-expiry block-height) err-formula-expired)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (<= (+ (get todays-transmutations refreshed-properties) essence-yield) (get daily-transmutation-cap refreshed-properties)) err-invalid-quantity)
    
    ;; Update reagent usage
    (map-set transmutable-reagents reagent (merge refreshed-properties {
      todays-transmutations: (+ (get todays-transmutations refreshed-properties) essence-yield)
    }))
    
    ;; Update vault
    (map-set reagent-vaults reagent (+ (get-reagent-vault-holdings reagent) quantity))
    
    ;; Increment seal
    (map-set practitioner-seals tx-sender (+ current-seal u1))
    
    ;; Record chronicle
    (map-set transmutation-chronicles 
      {practitioner: tx-sender, seal: seal}
      {
        reagent: reagent,
        quantity: quantity,
        essence-yield: essence-yield,
        transmuter: tx-sender,
        chronicle-height: block-height,
        transmutation-complete: true
      }
    )
    
    (ok {essence-yield: essence-yield, levy: levy, seal: (+ current-seal u1)})
  )
)

(define-public (facilitate-transmutation (practitioner principal) (reagent principal) (quantity uint) (seal uint))
  (let (
    (transmuter-credentials (unwrap! (map-get? certified-transmuters tx-sender) err-transmuter-not-certified))
    (reagent-properties (unwrap! (map-get? transmutable-reagents reagent) err-reagent-not-transmutable))
    (essence-yield (unwrap! (calculate-essence-yield reagent quantity) err-invalid-quantity))
  )
    (asserts! (not (var-get laboratory-sealed)) err-alchemist-only)
    (asserts! (get certification-valid transmuter-credentials) err-transmuter-not-certified)
    (asserts! (get alchemically-active reagent-properties) err-reagent-not-transmutable)
    
    ;; Update transmuter stats
    (map-set certified-transmuters tx-sender (merge transmuter-credentials {
      successful-transmutations: (+ (get successful-transmutations transmuter-credentials) u1),
      mastery-score: (+ (get mastery-score transmuter-credentials) u1)
    }))
    
    (ok true)
  )
)

(define-public (extract-vault-holdings (reagent principal) (quantity uint) (beneficiary principal))
  (let (
    (current-holdings (get-reagent-vault-holdings reagent))
  )
    (asserts! (is-eq tx-sender grand-alchemist) err-alchemist-only)
    (asserts! (<= quantity current-holdings) err-insufficient-essence)
    (map-set reagent-vaults reagent (- current-holdings quantity))
    (ok true)
  )
)

;; Initialize contract
(begin
  (map-set practitioner-seals grand-alchemist u0)
)