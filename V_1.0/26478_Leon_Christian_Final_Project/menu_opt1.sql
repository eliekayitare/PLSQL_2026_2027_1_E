ACCEPT v_fid NUMBER PROMPT 'Enter Farmer ID: '
ACCEPT v_mkt CHAR PROMPT 'Enter Market Name: '
ACCEPT v_com CHAR PROMPT 'Enter Commodity: '
ACCEPT v_qty NUMBER PROMPT 'Enter Quantity (kg): '
ACCEPT v_prc NUMBER PROMPT 'Enter Price per kg: '
ACCEPT v_dt CHAR PROMPT 'Enter Harvest Date (YYYY-MM-DD): '

EXEC agrifin_menu(1, p_farmer_id => &v_fid, p_market => '&v_mkt', p_commodity => '&v_com', p_qty => &v_qty, p_price => &v_prc, p_date => TO_DATE('&v_dt', 'YYYY-MM-DD'));
