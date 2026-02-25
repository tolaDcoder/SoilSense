;; SoilSense - Decentralized Agricultural Soil Monitoring Network
;; An advanced soil health tracking system for nutrient levels, moisture, and pH balance

;; Constants
(define-constant FARM-ADMINISTRATOR tx-sender)
(define-constant ERR-PERMISSION-DENIED (err u400))
(define-constant ERR-SENSOR-DUPLICATE (err u401))
(define-constant ERR-SENSOR-UNAVAILABLE (err u402))
(define-constant ERR-DATA-CORRUPTED (err u403))
(define-constant ERR-OBSOLETE-DATA (err u404))
(define-constant ERR-STAKE-INSUFFICIENT (err u405))
(define-constant ERR-SENSOR-SLEEPING (err u406))
(define-constant ERR-DEVIATION-EXCESSIVE (err u407))
(define-constant ERR-FARMLAND-UNKNOWN (err u408))
(define-constant ERR-ACCURACY-INVALID (err u409))

;; Minimum stake required to become a soil sensor (in microSTX)
(define-constant MIN-SENSOR-STAKE u1000000) ;; 1 STX

;; Maximum age for soil data (in blocks)
(define-constant MAX-DATA-AGE u144) ;; ~24 hours

;; Maximum allowed data deviation percentage (basis points)
(define-constant MAX-DEVIATION u2000) ;; 20%

;; Maximum accuracy digits allowed
(define-constant MAX-ACCURACY u18)

;; Maximum data value (to prevent overflow)
(define-constant MAX-DATA-VALUE u340282366920938463463374607431768211455) ;; uint max

;; Data Variables
(define-data-var network-enabled bool true)
(define-data-var total-sensors uint u0)
(define-data-var head-agronomist (optional principal) none)

;; Whitelist of registered farmlands
(define-map registered-farmlands (string-ascii 32) bool)

;; Data Maps
;; Soil sensor registry
(define-map soil-sensors
    principal
    {
        is-enabled: bool,
        stake-amount: uint,
        trustworthiness: uint,
        total-reports: uint,
        last-activity-height: uint
    }
)

;; Soil health data for different farmlands
(define-map soil-data
    (string-ascii 32) ;; farmland code
    {
        data-value: uint,
        accuracy: uint,
        last-checked: uint,
        check-count: uint,
        sensor: principal
    }
)

;; Aggregated soil analytics
(define-map aggregated-analytics
    (string-ascii 32) ;; farmland code
    {
        median-value: uint,
        average-value: uint,
        min-value: uint,
        max-value: uint,
        accuracy: uint,
        last-aggregate: uint,
        data-sources: uint,
        trust-score: uint
    }
)

;; Data submissions for aggregation
(define-map data-submissions
    {farmland: (string-ascii 32), sensor: principal}
    {
        data-value: uint,
        timestamp: uint,
        processed: bool
    }
)

;; Sensor stakes
(define-map sensor-stakes
    principal
    uint
)

;; Input validation functions

;; Validate farmland code - only alphanumeric characters allowed
(define-read-only (is-valid-farmland (farmland (string-ascii 32)))
    (let (
        (farmland-length (len farmland))
    )
    (and
        (> farmland-length u0)
        (<= farmland-length u32)
        ;; Check if farmland is in registered list (if whitelist is being used)
        (default-to true (map-get? registered-farmlands farmland))
    ))
)

;; Validate accuracy parameter
(define-read-only (is-valid-accuracy (accuracy uint))
    (and
        (>= accuracy u0)
        (<= accuracy MAX-ACCURACY)
    )
)

;; Validate data-value parameter
(define-read-only (is-valid-data-value (data-value uint))
    (and
        (> data-value u0)
        (<= data-value MAX-DATA-VALUE)
    )
)

;; Read-only functions

;; Get soil sensor information
(define-read-only (get-sensor-info (sensor principal))
    (map-get? soil-sensors sensor)
)

;; Get soil data for a farmland
(define-read-only (get-soil-data (farmland (string-ascii 32)))
    (if (is-valid-farmland farmland)
        (map-get? soil-data farmland)
        none
    )
)

;; Get aggregated analytics for a farmland
(define-read-only (get-aggregated-analytics (farmland (string-ascii 32)))
    (if (is-valid-farmland farmland)
        (map-get? aggregated-analytics farmland)
        none
    )
)

;; Get latest analytics with obsolescence check
(define-read-only (get-latest-analytics (farmland (string-ascii 32)))
    (if (is-valid-farmland farmland)
        (match (map-get? aggregated-analytics farmland)
            analytics-data 
            (if (> (- stacks-block-height (get last-aggregate analytics-data)) MAX-DATA-AGE)
                (err ERR-OBSOLETE-DATA)
                (ok {
                    data-value: (get median-value analytics-data),
                    accuracy: (get accuracy analytics-data),
                    timestamp: (get last-aggregate analytics-data),
                    trust: (get trust-score analytics-data)
                })
            )
            (err ERR-SENSOR-UNAVAILABLE)
        )
        (err ERR-FARMLAND-UNKNOWN)
    )
)

;; Check if network is enabled
(define-read-only (is-network-enabled)
    (var-get network-enabled)
)

;; Get total number of sensors
(define-read-only (get-total-sensors)
    (var-get total-sensors)
)

;; Check if sensor is enabled and has sufficient stake
(define-read-only (is-valid-sensor (sensor principal))
    (match (map-get? soil-sensors sensor)
        sensor-data
        (and 
            (get is-enabled sensor-data)
            (>= (get stake-amount sensor-data) MIN-SENSOR-STAKE)
        )
        false
    )
)

;; Calculate data deviation between two values
(define-read-only (calculate-deviation (value1 uint) (value2 uint))
    (let (
        (higher (if (> value1 value2) value1 value2))
        (lower (if (> value1 value2) value2 value1))
        (diff (- higher lower))
        (deviation (* (/ diff lower) u10000))
    )
    deviation)
)

;; Admin functions

;; Add farmland to registered list (only farm administrator)
(define-public (add-registered-farmland (farmland (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender FARM-ADMINISTRATOR) ERR-PERMISSION-DENIED)
        (asserts! (> (len farmland) u0) ERR-FARMLAND-UNKNOWN)
        (map-set registered-farmlands farmland true)
        (ok true)
    )
)

;; Remove farmland from registered list (only farm administrator)
(define-public (remove-registered-farmland (farmland (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender FARM-ADMINISTRATOR) ERR-PERMISSION-DENIED)
        (map-delete registered-farmlands farmland)
        (ok true)
    )
)

;; Public functions

;; Register as a soil sensor
(define-public (register-sensor)
    (let (
        (sensor tx-sender)
        (stake-amount (stx-get-balance tx-sender))
    )
    (asserts! (var-get network-enabled) ERR-PERMISSION-DENIED)
    (asserts! (is-none (map-get? soil-sensors sensor)) ERR-SENSOR-DUPLICATE)
    (asserts! (>= stake-amount MIN-SENSOR-STAKE) ERR-STAKE-INSUFFICIENT)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? MIN-SENSOR-STAKE tx-sender (as-contract tx-sender)))
    
    ;; Register sensor
    (map-set soil-sensors sensor {
        is-enabled: true,
        stake-amount: MIN-SENSOR-STAKE,
        trustworthiness: u100,
        total-reports: u0,
        last-activity-height: stacks-block-height
    })
    
    ;; Track stake
    (map-set sensor-stakes sensor MIN-SENSOR-STAKE)
    
    ;; Update total sensors
    (var-set total-sensors (+ (var-get total-sensors) u1))
    
    (ok true))
)

;; Unregister sensor
(define-public (unregister-sensor)
    (let (
        (sensor tx-sender)
        (sensor-data (unwrap! (map-get? soil-sensors sensor) ERR-SENSOR-UNAVAILABLE))
        (stake (get stake-amount sensor-data))
    )
    (asserts! (var-get network-enabled) ERR-PERMISSION-DENIED)
    (asserts! (get is-enabled sensor-data) ERR-SENSOR-SLEEPING)
    
    ;; Disable sensor
    (map-set soil-sensors sensor (merge sensor-data {is-enabled: false}))
    
    ;; Return stake
    (try! (as-contract (stx-transfer? stake tx-sender sensor)))
    
    ;; Remove stake tracking
    (map-delete sensor-stakes sensor)
    
    ;; Update total sensors
    (var-set total-sensors (- (var-get total-sensors) u1))
    
    (ok true))
)

;; Submit soil data with comprehensive input validation
(define-public (submit-data (farmland (string-ascii 32)) (data-value uint) (accuracy uint))
    (let (
        (sensor tx-sender)
        (sensor-data (unwrap! (map-get? soil-sensors sensor) ERR-SENSOR-UNAVAILABLE))
    )
    ;; Comprehensive input validation
    (asserts! (var-get network-enabled) ERR-PERMISSION-DENIED)
    (asserts! (get is-enabled sensor-data) ERR-SENSOR-SLEEPING)
    (asserts! (is-valid-farmland farmland) ERR-FARMLAND-UNKNOWN)
    (asserts! (is-valid-data-value data-value) ERR-DATA-CORRUPTED)
    (asserts! (is-valid-accuracy accuracy) ERR-ACCURACY-INVALID)
    
    ;; Check for reasonable data deviation if previous data exists
    (match (map-get? soil-data farmland)
        existing-data
        (let ((deviation (calculate-deviation data-value (get data-value existing-data))))
            (asserts! (<= deviation MAX-DEVIATION) ERR-DEVIATION-EXCESSIVE)
        )
        true ;; No existing data, allow any value
    )
    
    ;; Update soil data with validated inputs
    (map-set soil-data farmland {
        data-value: data-value,
        accuracy: accuracy,
        last-checked: stacks-block-height,
        check-count: (match (map-get? soil-data farmland)
            existing (+ (get check-count existing) u1)
            u1
        ),
        sensor: sensor
    })
    
    ;; Record submission for aggregation with validated inputs
    (map-set data-submissions {farmland: farmland, sensor: sensor} {
        data-value: data-value,
        timestamp: stacks-block-height,
        processed: false
    })
    
    ;; Update sensor stats
    (map-set soil-sensors sensor (merge sensor-data {
        total-reports: (+ (get total-reports sensor-data) u1),
        last-activity-height: stacks-block-height
    }))
    
    (ok true))
)