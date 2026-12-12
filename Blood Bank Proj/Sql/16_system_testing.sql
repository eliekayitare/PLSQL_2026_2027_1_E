SELECT facility_id,
       blood_group,
       total_units,
       reserved_units,
       available_units
FROM sim_source_inventory
ORDER BY blood_group;

SELECT request_id,
       blood_group,
       requested_units,
       approved_units,
       request_status
FROM blood_requests
ORDER BY request_id;


SELECT request_id,
       request_ref,
       blood_group,
       requested_units,
       priority_level,
       request_status
FROM blood_requests
ORDER BY request_id DESC;

SELECT request_id,
       blood_group,
       requested_units,
       approved_units,
       request_status,
       approved_by,
       approved_at
FROM blood_requests
WHERE request_id = 21;


SELECT order_id,
       request_id,
       blood_group,
       requested_units,
       delivery_mode,
       order_status
FROM replenishment_orders
WHERE request_id = 21
AND data_source = 'SIMULATED';


SELECT blood_group,
       total_units,
       reserved_units,
       available_units
FROM sim_source_inventory
WHERE blood_group = 'O+';