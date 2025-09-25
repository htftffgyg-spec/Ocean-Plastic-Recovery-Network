;; Ocean Plastic Recovery Network - Marine Ecosystem Monitoring Contract
;; Tracks ocean health metrics, marine biodiversity, and pollution impact using IoT and satellite data

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_DATA (err u201))
(define-constant ERR_SENSOR_NOT_FOUND (err u202))
(define-constant ERR_INVALID_COORDINATES (err u203))
(define-constant ERR_DUPLICATE_SENSOR (err u204))
(define-constant ERR_INVALID_PARAMETERS (err u205))

;; Health score thresholds
(define-constant HEALTH_EXCELLENT u90)
(define-constant HEALTH_GOOD u70)
(define-constant HEALTH_FAIR u50)
(define-constant HEALTH_POOR u30)

;; Pollution alert levels
(define-constant ALERT_NONE u0)
(define-constant ALERT_LOW u1)
(define-constant ALERT_MEDIUM u2)
(define-constant ALERT_HIGH u3)
(define-constant ALERT_CRITICAL u4)

;; Data Variables
(define-data-var sensor-counter uint u0)
(define-data-var measurement-counter uint u0)
(define-data-var total-sensors uint u0)
(define-data-var total-measurements uint u0)
(define-data-var last-global-update uint u0)

;; Data Maps

;; Sensor registry and metadata
(define-map ocean-sensors
    uint                                    ;; sensor-id
    {
        owner: principal,
        sensor-type: (string-ascii 20),
        latitude: int,
        longitude: int,
        depth-meters: uint,
        installation-date: uint,
        last-maintenance: uint,
        status: (string-ascii 15),
        manufacturer: (string-ascii 30),
        model: (string-ascii 30)
    }
)

;; Ocean health measurements from sensors
(define-map health-measurements
    uint                                    ;; measurement-id
    {
        sensor-id: uint,
        timestamp: uint,
        water-temperature: uint,            ;; Celsius * 100 (e.g., 2050 = 20.50C)
        ph-level: uint,                     ;; pH * 100 (e.g., 812 = 8.12 pH)
        dissolved-oxygen: uint,             ;; mg/L * 100
        salinity: uint,                     ;; PSU * 100
        turbidity: uint,                    ;; NTU * 100
        plastic-particles: uint,            ;; particles per cubic meter
        microplastic-density: uint,         ;; particles per liter
        oil-contamination: uint,            ;; ppb * 100
        heavy-metals: uint,                 ;; ppb * 100
        overall-health-score: uint          ;; 0-100 calculated health score
    }
)

;; Marine life population tracking
(define-map biodiversity-data
    uint                                    ;; observation-id
    {
        sensor-id: uint,
        timestamp: uint,
        species-count: uint,
        fish-population-estimate: uint,
        coral-coverage-percent: uint,
        coral-health-score: uint,
        endangered-species-sighted: uint,
        migration-patterns: (string-ascii 50),
        breeding-activity: uint,
        predator-prey-balance: uint
    }
)

;; Pollution incident tracking
(define-map pollution-incidents
    uint                                    ;; incident-id
    {
        reporter: principal,
        timestamp: uint,
        latitude: int,
        longitude: int,
        pollution-type: (string-ascii 30),
        severity-level: uint,
        affected-area-km2: uint,
        estimated-damage: uint,
        response-status: (string-ascii 20),
        cleanup-priority: uint,
        verification-status: (string-ascii 15)
    }
)

;; Regional ocean health aggregates
(define-map regional-health
    {lat-zone: int, lon-zone: int}          ;; Grid coordinates (lat/10, lon/10)
    {
        last-updated: uint,
        avg-health-score: uint,
        pollution-level: uint,
        biodiversity-index: uint,
        sensor-count: uint,
        total-measurements: uint,
        critical-alerts: uint
    }
)

;; Authorized sensor operators
(define-map authorized-operators
    principal
    {
        authorization-level: uint,          ;; 1=basic, 2=advanced, 3=expert
        authorized-by: principal,
        authorization-date: uint,
        sensor-limit: uint,
        active-sensors: uint
    }
)

;; Public Functions

;; Register a new ocean monitoring sensor
(define-public (register-sensor
    (sensor-type (string-ascii 20))
    (latitude int)
    (longitude int)
    (depth-meters uint)
    (manufacturer (string-ascii 30))
    (model (string-ascii 30))
)
    (let
        (
            (sensor-id (+ (var-get sensor-counter) u1))
            (timestamp sensor-id)
        )
        ;; Validate coordinates
        (asserts! (and (>= latitude (* -90 100)) (<= latitude (* 90 100))) ERR_INVALID_COORDINATES)
        (asserts! (and (>= longitude (* -180 100)) (<= longitude (* 180 100))) ERR_INVALID_COORDINATES)
        (asserts! (< depth-meters u10000) ERR_INVALID_PARAMETERS)  ;; Max 10km depth
        
        ;; Store sensor data
        (map-set ocean-sensors sensor-id
            {
                owner: tx-sender,
                sensor-type: sensor-type,
                latitude: latitude,
                longitude: longitude,
                depth-meters: depth-meters,
                installation-date: timestamp,
                last-maintenance: timestamp,
                status: "active",
                manufacturer: manufacturer,
                model: model
            }
        )
        
        ;; Update counters
        (var-set sensor-counter sensor-id)
        (var-set total-sensors (+ (var-get total-sensors) u1))
        
        ;; Update operator sensor count if authorized
        (update-operator-sensor-count tx-sender true)
        
        (ok sensor-id)
    )
)

;; Submit health measurement data from sensor
(define-public (submit-health-measurement
    (sensor-id uint)
    (water-temperature uint)
    (ph-level uint)
    (dissolved-oxygen uint)
    (salinity uint)
    (turbidity uint)
    (plastic-particles uint)
    (microplastic-density uint)
    (oil-contamination uint)
    (heavy-metals uint)
)
    (let
        (
            (measurement-id (+ (var-get measurement-counter) u1))
            (timestamp measurement-id)
            (sensor-data (unwrap! (map-get? ocean-sensors sensor-id) ERR_SENSOR_NOT_FOUND))
            (health-score (calculate-health-score water-temperature ph-level dissolved-oxygen turbidity plastic-particles))
        )
        ;; Verify sensor ownership
        (asserts! (is-eq tx-sender (get owner sensor-data)) ERR_UNAUTHORIZED)
        
        ;; Validate measurement ranges
        (asserts! (validate-measurement-ranges water-temperature ph-level dissolved-oxygen salinity turbidity) ERR_INVALID_DATA)
        
        ;; Store measurement
        (map-set health-measurements measurement-id
            {
                sensor-id: sensor-id,
                timestamp: timestamp,
                water-temperature: water-temperature,
                ph-level: ph-level,
                dissolved-oxygen: dissolved-oxygen,
                salinity: salinity,
                turbidity: turbidity,
                plastic-particles: plastic-particles,
                microplastic-density: microplastic-density,
                oil-contamination: oil-contamination,
                heavy-metals: heavy-metals,
                overall-health-score: health-score
            }
        )
        
        ;; Update counters
        (var-set measurement-counter measurement-id)
        (var-set total-measurements (+ (var-get total-measurements) u1))
        
        ;; Update regional health data
        (update-regional-health (get latitude sensor-data) (get longitude sensor-data) health-score)
        
        (ok measurement-id)
    )
)

;; Submit biodiversity observation
(define-public (submit-biodiversity-data
    (sensor-id uint)
    (species-count uint)
    (fish-population-estimate uint)
    (coral-coverage-percent uint)
    (coral-health-score uint)
    (endangered-species-sighted uint)
    (migration-patterns (string-ascii 50))
    (breeding-activity uint)
    (predator-prey-balance uint)
)
    (let
        (
            (observation-id (+ (var-get measurement-counter) u1))
            (timestamp observation-id)
            (sensor-data (unwrap! (map-get? ocean-sensors sensor-id) ERR_SENSOR_NOT_FOUND))
        )
        ;; Verify sensor ownership
        (asserts! (is-eq tx-sender (get owner sensor-data)) ERR_UNAUTHORIZED)
        
        ;; Validate data ranges
        (asserts! (<= coral-coverage-percent u100) ERR_INVALID_DATA)
        (asserts! (<= coral-health-score u100) ERR_INVALID_DATA)
        (asserts! (<= breeding-activity u10) ERR_INVALID_DATA)
        (asserts! (<= predator-prey-balance u10) ERR_INVALID_DATA)
        
        ;; Store biodiversity data
        (map-set biodiversity-data observation-id
            {
                sensor-id: sensor-id,
                timestamp: timestamp,
                species-count: species-count,
                fish-population-estimate: fish-population-estimate,
                coral-coverage-percent: coral-coverage-percent,
                coral-health-score: coral-health-score,
                endangered-species-sighted: endangered-species-sighted,
                migration-patterns: migration-patterns,
                breeding-activity: breeding-activity,
                predator-prey-balance: predator-prey-balance
            }
        )
        
        (ok observation-id)
    )
)

;; Report pollution incident
(define-public (report-pollution-incident
    (latitude int)
    (longitude int)
    (pollution-type (string-ascii 30))
    (severity-level uint)
    (affected-area-km2 uint)
    (estimated-damage uint)
)
    (let
        (
            (incident-id (+ (var-get measurement-counter) u1))
            (timestamp incident-id)
        )
        ;; Validate inputs
        (asserts! (and (>= latitude (* -90 100)) (<= latitude (* 90 100))) ERR_INVALID_COORDINATES)
        (asserts! (and (>= longitude (* -180 100)) (<= longitude (* 180 100))) ERR_INVALID_COORDINATES)
        (asserts! (<= severity-level u4) ERR_INVALID_DATA)
        
        ;; Store incident data
        (map-set pollution-incidents incident-id
            {
                reporter: tx-sender,
                timestamp: timestamp,
                latitude: latitude,
                longitude: longitude,
                pollution-type: pollution-type,
                severity-level: severity-level,
                affected-area-km2: affected-area-km2,
                estimated-damage: estimated-damage,
                response-status: "reported",
                cleanup-priority: severity-level,
                verification-status: "pending"
            }
        )
        
        (ok incident-id)
    )
)

;; Update sensor status (maintenance, repair, etc.)
(define-public (update-sensor-status (sensor-id uint) (new-status (string-ascii 15)))
    (let
        (
            (sensor-data (unwrap! (map-get? ocean-sensors sensor-id) ERR_SENSOR_NOT_FOUND))
            (timestamp sensor-id)
        )
        ;; Only sensor owner can update status
        (asserts! (is-eq tx-sender (get owner sensor-data)) ERR_UNAUTHORIZED)
        
        ;; Update sensor status
        (map-set ocean-sensors sensor-id
            (merge sensor-data {
                status: new-status,
                last-maintenance: timestamp
            })
        )
        
        (ok true)
    )
)

;; Authorize sensor operator
(define-public (authorize-operator (operator principal) (level uint) (sensor-limit uint))
    (begin
        ;; Only contract owner can authorize
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= level u3) ERR_INVALID_DATA)
        
        (map-set authorized-operators operator
            {
                authorization-level: level,
                authorized-by: tx-sender,
                authorization-date: (var-get sensor-counter),
                sensor-limit: sensor-limit,
                active-sensors: u0
            }
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get sensor details
(define-read-only (get-sensor (sensor-id uint))
    (map-get? ocean-sensors sensor-id)
)

;; Get health measurement
(define-read-only (get-health-measurement (measurement-id uint))
    (map-get? health-measurements measurement-id)
)

;; Get biodiversity data
(define-read-only (get-biodiversity-data (observation-id uint))
    (map-get? biodiversity-data observation-id)
)

;; Get pollution incident
(define-read-only (get-pollution-incident (incident-id uint))
    (map-get? pollution-incidents incident-id)
)

;; Get regional health data
(define-read-only (get-regional-health (lat-zone int) (lon-zone int))
    (map-get? regional-health {lat-zone: lat-zone, lon-zone: lon-zone})
)

;; Get operator authorization
(define-read-only (get-operator-authorization (operator principal))
    (map-get? authorized-operators operator)
)

;; Get system statistics
(define-read-only (get-system-stats)
    {
        total-sensors: (var-get total-sensors),
        total-measurements: (var-get total-measurements),
        sensor-counter: (var-get sensor-counter),
        measurement-counter: (var-get measurement-counter),
        last-global-update: (var-get last-global-update)
    }
)

;; Calculate ocean health score for a region
(define-read-only (calculate-regional-health (lat-zone int) (lon-zone int))
    (match (map-get? regional-health {lat-zone: lat-zone, lon-zone: lon-zone})
        regional-data
            (let
                (
                    (base-score (get avg-health-score regional-data))
                    (pollution-penalty (* (get pollution-level regional-data) u5))
                    (biodiversity-bonus (/ (get biodiversity-index regional-data) u10))
                )
                (if (> pollution-penalty base-score)
                    u0
                    (+ (- base-score pollution-penalty) biodiversity-bonus)
                )
            )
        u50  ;; Default neutral score if no data
    )
)

;; Private Functions

;; Calculate overall health score from multiple parameters
(define-private (calculate-health-score (temperature uint) (ph uint) (oxygen uint) (turbidity uint) (plastic-particles uint))
    (let
        (
            (temp-score (calculate-temperature-score temperature))
            (ph-score (calculate-ph-score ph))
            (oxygen-score (calculate-oxygen-score oxygen))
            (turbidity-score (calculate-turbidity-score turbidity))
            (plastic-penalty (calculate-plastic-penalty plastic-particles))
        )
        (let
            (
                (base-score (/ (+ temp-score ph-score oxygen-score turbidity-score) u4))
            )
            (if (> plastic-penalty base-score)
                u0
                (- base-score plastic-penalty)
            )
        )
    )
)

;; Temperature scoring (optimal around 15-25C)
(define-private (calculate-temperature-score (temp uint))
    (if (and (>= temp u1500) (<= temp u2500))
        u100
        (if (and (>= temp u1000) (<= temp u3000))
            u80
            (if (and (>= temp u500) (<= temp u3500))
                u60
                u20
            )
        )
    )
)

;; pH scoring (optimal around 8.0-8.3)
(define-private (calculate-ph-score (ph uint))
    (if (and (>= ph u800) (<= ph u830))
        u100
        (if (and (>= ph u750) (<= ph u850))
            u80
            (if (and (>= ph u700) (<= ph u900))
                u60
                u20
            )
        )
    )
)

;; Oxygen scoring (higher is better, > 6 mg/L is good)
(define-private (calculate-oxygen-score (oxygen uint))
    (if (>= oxygen u600)
        u100
        (if (>= oxygen u400)
            u80
            (if (>= oxygen u200)
                u60
                u20
            )
        )
    )
)

;; Turbidity scoring (lower is better, < 1 NTU is excellent)
(define-private (calculate-turbidity-score (turbidity uint))
    (if (<= turbidity u100)
        u100
        (if (<= turbidity u300)
            u80
            (if (<= turbidity u500)
                u60
                u20
            )
        )
    )
)

;; Calculate plastic pollution penalty
(define-private (calculate-plastic-penalty (particles uint))
    (if (<= particles u100)
        u0
        (if (<= particles u1000)
            u5
            (if (<= particles u10000)
                u15
                u30
            )
        )
    )
)

;; Validate measurement ranges
(define-private (validate-measurement-ranges (temp uint) (ph uint) (oxygen uint) (salinity uint) (turbidity uint))
    (and
        (and (>= temp u0) (<= temp u5000))      ;; -40C to 50C
        (and (>= ph u0) (<= ph u1400))          ;; 0 to 14 pH
        (and (>= oxygen u0) (<= oxygen u2000))  ;; 0 to 20 mg/L
        (and (>= salinity u0) (<= salinity u4000)) ;; 0 to 40 PSU
        (and (>= turbidity u0) (<= turbidity u10000)) ;; 0 to 100 NTU
    )
)

;; Update regional health aggregates
(define-private (update-regional-health (latitude int) (longitude int) (health-score uint))
    (let
        (
            (lat-zone (/ latitude 1000))  ;; 0.1 degree zones
            (lon-zone (/ longitude 1000))
            (timestamp (var-get sensor-counter))
        )
        (match (map-get? regional-health {lat-zone: lat-zone, lon-zone: lon-zone})
            existing-data
                (map-set regional-health {lat-zone: lat-zone, lon-zone: lon-zone}
                    (merge existing-data {
                        last-updated: timestamp,
                        avg-health-score: (/ (+ (get avg-health-score existing-data) health-score) u2),
                        total-measurements: (+ (get total-measurements existing-data) u1)
                    })
                )
            ;; Create new regional data
            (map-set regional-health {lat-zone: lat-zone, lon-zone: lon-zone}
                {
                    last-updated: timestamp,
                    avg-health-score: health-score,
                    pollution-level: u1,
                    biodiversity-index: u50,
                    sensor-count: u1,
                    total-measurements: u1,
                    critical-alerts: u0
                }
            )
        )
    )
)

;; Update operator sensor count
(define-private (update-operator-sensor-count (operator principal) (increment bool))
    (match (map-get? authorized-operators operator)
        auth-data
            (map-set authorized-operators operator
                (merge auth-data {
                    active-sensors: (if increment 
                        (+ (get active-sensors auth-data) u1)
                        (- (get active-sensors auth-data) u1)
                    )
                })
            )
        true  ;; No authorization required for basic operation
    )
)