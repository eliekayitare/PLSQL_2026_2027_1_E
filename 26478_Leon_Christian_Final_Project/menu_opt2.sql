ACCEPT v_fid NUMBER PROMPT 'Enter Farmer ID: '
ACCEPT v_hid NUMBER PROMPT 'Enter Harvest ID: '
ACCEPT v_amt NUMBER PROMPT 'Enter Loan Amount Requested: '
ACCEPT v_mon NUMBER PROMPT 'Enter Term (Months 1-24): '

EXEC agrifin_menu(2, p_farmer_id => &v_fid, p_harvest_id => &v_hid, p_amount => &v_amt, p_months => &v_mon);
