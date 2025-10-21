;; Retail Customer Analytics - Behavior Analyzer Contract
;; This contract analyzes customer shopping behavior and patterns for retail personalization
;; Provides privacy-preserving analytics with blockchain verification and consent management

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_CUSTOMER_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_INSUFFICIENT_PERMISSIONS (err u103))
(define-constant ERR_ANALYTICS_ERROR (err u104))
(define-constant ERR_PRIVACY_VIOLATION (err u105))
(define-constant ERR_CONSENT_REQUIRED (err u106))
(define-constant ERR_INVALID_SEGMENT (err u107))
(define-constant ERR_MODEL_NOT_FOUND (err u108))
(define-constant ERR_PREDICTION_FAILED (err u109))

;; Customer Behavior Categories
(define-constant CATEGORY_FREQUENT_BUYER u0)
(define-constant CATEGORY_OCCASIONAL_BUYER u1)
(define-constant CATEGORY_SEASONAL_BUYER u2)
(define-constant CATEGORY_PRICE_SENSITIVE u3)
(define-constant CATEGORY_BRAND_LOYAL u4)
(define-constant CATEGORY_IMPULSE_BUYER u5)
(define-constant CATEGORY_RESEARCH_ORIENTED u6)

;; Privacy Levels
(define-constant PRIVACY_PUBLIC u0)
(define-constant PRIVACY_RESTRICTED u1)
(define-constant PRIVACY_PRIVATE u2)
(define-constant PRIVACY_ENCRYPTED u3)

;; Data Variables
(define-data-var total-customers uint u0)
(define-data-var total-interactions uint u0)
(define-data-var analytics-enabled bool true)
(define-data-var min-privacy-level uint PRIVACY_RESTRICTED)

;; Data Maps
(define-map customers principal {
  customer-id: uint,
  registration-date: uint,
  total-purchases: uint,
  total-amount-spent: uint,
  last-purchase-date: uint,
  behavior-category: uint,
  privacy-level: uint,
  consent-analytics: bool,
  consent-marketing: bool,
  consent-sharing: bool,
  churn-risk-score: uint, ;; 0-100
  lifetime-value: uint
})

(define-map customer-preferences principal {
  preferred-categories: (list 10 (string-ascii 50)),
  price-sensitivity: uint, ;; 0-100
  brand-loyalty-score: uint, ;; 0-100
  seasonal-patterns: (list 4 uint), ;; Quarterly preferences
  channel-preferences: (list 5 uint), ;; Online, mobile, store, etc.
  communication-preferences: (list 3 bool) ;; Email, SMS, push notifications
})

(define-map purchase-history principal (list 50 {
  purchase-id: uint,
  amount: uint,
  category: (string-ascii 50),
  date: uint,
  channel: uint,
  discount-used: bool
}))

(define-map behavior-segments uint {
  segment-name: (string-ascii 100),
  description: (string-ascii 200),
  customer-count: uint,
  avg-purchase-frequency: uint,
  avg-order-value: uint,
  churn-rate: uint
})

(define-map analytics-models uint {
  model-name: (string-ascii 100),
  model-type: (string-ascii 50), ;; "churn", "ltv", "recommendation", "segmentation"
  accuracy: uint, ;; 0-100
  last-trained: uint,
  active: bool
})

(define-map retailer-permissions principal {
  can-view-analytics: bool,
  can-export-data: bool,
  can-create-segments: bool,
  can-run-predictions: bool,
  data-access-level: uint
})

(define-map interaction-log uint {
  customer: principal,
  interaction-type: (string-ascii 50),
  timestamp: uint,
  data-hash: (buff 32),
  privacy-level: uint
})

;; Read-only functions
(define-read-only (get-customer (customer principal))
  (map-get? customers customer)
)

(define-read-only (get-customer-preferences (customer principal))
  (map-get? customer-preferences customer)
)

(define-read-only (get-purchase-history (customer principal))
  (default-to (list) (map-get? purchase-history customer))
)

(define-read-only (get-behavior-segment (segment-id uint))
  (map-get? behavior-segments segment-id)
)

(define-read-only (get-analytics-model (model-id uint))
  (map-get? analytics-models model-id)
)

(define-read-only (get-retailer-permissions (retailer principal))
  (map-get? retailer-permissions retailer)
)

(define-read-only (get-total-customers)
  (var-get total-customers)
)

(define-read-only (get-total-interactions)
  (var-get total-interactions)
)

(define-read-only (calculate-churn-risk (customer principal))
  (match (get-customer customer)
    customer-data
      (let (
        (days-since-last-purchase (- block-height (get last-purchase-date customer-data)))
        (purchase-frequency (/ (get total-purchases customer-data) 
                              (- block-height (get registration-date customer-data))))
        (avg-order-value (/ (get total-amount-spent customer-data) 
                           (get total-purchases customer-data)))
      )
        ;; Simple churn risk calculation based on recency and frequency
        (if (> days-since-last-purchase u1000) ;; ~1000 blocks since last purchase
          (if (< purchase-frequency u1) u90 u60) ;; High risk if infrequent buyer
          (if (< purchase-frequency u2) u30 u10)  ;; Low risk if recent purchase
        )
      )
    u50 ;; Default risk if customer not found
  )
)

(define-read-only (get-customer-segment (customer principal))
  (match (get-customer customer)
    customer-data (get behavior-category customer-data)
    u999 ;; Invalid segment if customer not found
  )
)

;; Private functions
(define-private (has-analytics-consent (customer principal))
  (match (get-customer customer)
    customer-data (get consent-analytics customer-data)
    false
  )
)

(define-private (meets-privacy-requirements (customer principal) (required-level uint))
  (match (get-customer customer)
    customer-data (<= required-level (get privacy-level customer-data))
    false
  )
)

(define-private (log-interaction (customer principal) (interaction-type (string-ascii 50)) (data-hash (buff 32)))
  (let (
    (interaction-id (var-get total-interactions))
    (privacy-level (match (get-customer customer)
                     customer-data (get privacy-level customer-data)
                     PRIVACY_PRIVATE))
  )
    (map-set interaction-log interaction-id {
      customer: customer,
      interaction-type: interaction-type,
      timestamp: block-height,
      data-hash: data-hash,
      privacy-level: privacy-level
    })
    (var-set total-interactions (+ interaction-id u1))
  )
)

(define-private (update-behavior-category (customer principal))
  (match (get-customer customer)
    customer-data
      (let (
        (time-diff (- block-height (get registration-date customer-data)))
        (purchase-frequency (/ (get total-purchases customer-data) 
                              (if (> time-diff u0) time-diff u1)))
        (purchase-count (get total-purchases customer-data))
        (avg-order-value (/ (get total-amount-spent customer-data) 
                           (if (> purchase-count u0) purchase-count u1)))
        (recency (- block-height (get last-purchase-date customer-data)))
      )
        (let (
          (new-category
            (if (>= purchase-frequency u10) CATEGORY_FREQUENT_BUYER
            (if (and (>= purchase-frequency u2) (<= recency u100)) CATEGORY_OCCASIONAL_BUYER
            (if (> recency u500) CATEGORY_SEASONAL_BUYER
            (if (< avg-order-value u50) CATEGORY_PRICE_SENSITIVE
            CATEGORY_IMPULSE_BUYER)))))
        )
          (map-set customers customer (merge customer-data {behavior-category: new-category}))
        )
      )
    false
  )
)

;; Public functions
(define-public (register-customer (privacy-level uint) (consent-analytics bool) (consent-marketing bool))
  (let ((customer-id (+ (var-get total-customers) u1)))
    (asserts! (<= privacy-level PRIVACY_ENCRYPTED) ERR_INVALID_DATA)
    (asserts! (is-none (get-customer tx-sender)) ERR_CUSTOMER_NOT_FOUND) ;; Customer shouldn't already exist
    
    (map-set customers tx-sender {
      customer-id: customer-id,
      registration-date: block-height,
      total-purchases: u0,
      total-amount-spent: u0,
      last-purchase-date: block-height,
      behavior-category: CATEGORY_OCCASIONAL_BUYER,
      privacy-level: privacy-level,
      consent-analytics: consent-analytics,
      consent-marketing: consent-marketing,
      consent-sharing: false,
      churn-risk-score: u10,
      lifetime-value: u0
    })
    
    (var-set total-customers customer-id)
    (log-interaction tx-sender "registration" 0x00)
    
    (ok customer-id)
  )
)

(define-public (update-privacy-settings (new-privacy-level uint) (analytics-consent bool) (marketing-consent bool))
  (let ((customer-data (unwrap! (get-customer tx-sender) ERR_CUSTOMER_NOT_FOUND)))
    (asserts! (<= new-privacy-level PRIVACY_ENCRYPTED) ERR_INVALID_DATA)
    
    (map-set customers tx-sender (merge customer-data {
      privacy-level: new-privacy-level,
      consent-analytics: analytics-consent,
      consent-marketing: marketing-consent
    }))
    
    (log-interaction tx-sender "privacy-update" 0x00)
    (ok true)
  )
)

(define-public (record-purchase (amount uint) (category (string-ascii 50)) (channel uint) (discount-used bool))
  (let (
    (customer-data (unwrap! (get-customer tx-sender) ERR_CUSTOMER_NOT_FOUND))
    (current-history (get-purchase-history tx-sender))
    (purchase-id (+ (get total-purchases customer-data) u1))
  )
    (asserts! (> amount u0) ERR_INVALID_DATA)
    (asserts! (> (len category) u0) ERR_INVALID_DATA)
    
    ;; Update customer data
    (map-set customers tx-sender (merge customer-data {
      total-purchases: purchase-id,
      total-amount-spent: (+ (get total-amount-spent customer-data) amount),
      last-purchase-date: block-height,
      lifetime-value: (+ (get lifetime-value customer-data) amount)
    }))
    
    ;; Add to purchase history
    (let (
      (new-purchase {
        purchase-id: purchase-id,
        amount: amount,
        category: category,
        date: block-height,
        channel: channel,
        discount-used: discount-used
      })
    )
      (map-set purchase-history tx-sender 
        (unwrap-panic (as-max-len? (append current-history new-purchase) u50)))
    )
    
    ;; Update behavior category
    (update-behavior-category tx-sender)
    
    ;; Log interaction
    (log-interaction tx-sender "purchase" (sha256 (unwrap-panic (to-consensus-buff? amount))))
    
    (ok purchase-id)
  )
)

(define-public (update-preferences 
    (preferred-categories (list 10 (string-ascii 50)))
    (price-sensitivity uint)
    (brand-loyalty uint)
  )
  (let ((customer-data (unwrap! (get-customer tx-sender) ERR_CUSTOMER_NOT_FOUND)))
    (asserts! (has-analytics-consent tx-sender) ERR_CONSENT_REQUIRED)
    (asserts! (<= price-sensitivity u100) ERR_INVALID_DATA)
    (asserts! (<= brand-loyalty u100) ERR_INVALID_DATA)
    
    (map-set customer-preferences tx-sender {
      preferred-categories: preferred-categories,
      price-sensitivity: price-sensitivity,
      brand-loyalty-score: brand-loyalty,
      seasonal-patterns: (list u25 u25 u25 u25), ;; Default equal distribution
      channel-preferences: (list u20 u20 u20 u20 u20), ;; Default equal preferences
      communication-preferences: (list true false false) ;; Default email only
    })
    
    (log-interaction tx-sender "preferences-update" 0x00)
    (ok true)
  )
)

(define-public (analyze-customer-behavior (customer principal))
  (let ((retailer-perms (unwrap! (get-retailer-permissions tx-sender) ERR_UNAUTHORIZED)))
    (asserts! (get can-view-analytics retailer-perms) ERR_INSUFFICIENT_PERMISSIONS)
    (asserts! (has-analytics-consent customer) ERR_CONSENT_REQUIRED)
    
    (let (
      (customer-data (unwrap! (get-customer customer) ERR_CUSTOMER_NOT_FOUND))
      (preferences (get-customer-preferences customer))
      (churn-risk (calculate-churn-risk customer))
    )
      (ok {
        behavior-category: (get behavior-category customer-data),
        churn-risk: churn-risk,
        lifetime-value: (get lifetime-value customer-data),
        total-purchases: (get total-purchases customer-data),
        avg-order-value: (let ((purchase-count (get total-purchases customer-data)))
                          (/ (get total-amount-spent customer-data) 
                             (if (> purchase-count u0) purchase-count u1))),
        last-purchase-days: (- block-height (get last-purchase-date customer-data))
      })
    )
  )
)

(define-public (create-behavior-segment 
    (segment-name (string-ascii 100))
    (description (string-ascii 200))
    (criteria-category uint)
  )
  (let ((retailer-perms (unwrap! (get-retailer-permissions tx-sender) ERR_UNAUTHORIZED)))
    (asserts! (get can-create-segments retailer-perms) ERR_INSUFFICIENT_PERMISSIONS)
    (asserts! (> (len segment-name) u0) ERR_INVALID_DATA)
    
    (let ((segment-id (+ (len (list CATEGORY_FREQUENT_BUYER)) u1)))
      (map-set behavior-segments segment-id {
        segment-name: segment-name,
        description: description,
        customer-count: u0,
        avg-purchase-frequency: u0,
        avg-order-value: u0,
        churn-rate: u0
      })
      
      (ok segment-id)
    )
  )
)

(define-public (predict-customer-behavior (customer principal) (prediction-type (string-ascii 50)))
  (let ((retailer-perms (unwrap! (get-retailer-permissions tx-sender) ERR_UNAUTHORIZED)))
    (asserts! (get can-run-predictions retailer-perms) ERR_INSUFFICIENT_PERMISSIONS)
    (asserts! (has-analytics-consent customer) ERR_CONSENT_REQUIRED)
    
    (let ((customer-data (unwrap! (get-customer customer) ERR_CUSTOMER_NOT_FOUND)))
      ;; Simple prediction based on historical data
      (if (is-eq prediction-type "churn")
        (ok (calculate-churn-risk customer))
      (if (is-eq prediction-type "ltv")
        (ok (* (get lifetime-value customer-data) u2)) ;; Simple LTV projection
      (if (is-eq prediction-type "next-purchase")
        (let ((purchase-count (get total-purchases customer-data))
              (avg-days-between (/ u365 (if (> purchase-count u0) purchase-count u1))))
          (ok (+ block-height avg-days-between))
        )
        (ok u0) ;; Default prediction value
      )))
    )
  )
)

;; Retailer management functions
(define-public (register-retailer (can-view bool) (can-export bool) (can-create-segments bool) (access-level uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= access-level PRIVACY_ENCRYPTED) ERR_INVALID_DATA)
    
    (ok (map-set retailer-permissions tx-sender {
      can-view-analytics: can-view,
      can-export-data: can-export,
      can-create-segments: can-create-segments,
      can-run-predictions: true,
      data-access-level: access-level
    }))
  )
)

;; Admin functions
(define-public (update-analytics-settings (enabled bool) (min-privacy uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= min-privacy PRIVACY_ENCRYPTED) ERR_INVALID_DATA)
    
    (var-set analytics-enabled enabled)
    (var-set min-privacy-level min-privacy)
    (ok true)
  )
)

(define-public (get-analytics-summary)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok {
      total-customers: (var-get total-customers),
      total-interactions: (var-get total-interactions),
      analytics-enabled: (var-get analytics-enabled),
      min-privacy-level: (var-get min-privacy-level)
    })
  )
)


;; title: behavior-analyzer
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

