ACCEPT v_fid NUMBER PROMPT 'Enter Farmer ID: '

EXEC agrifin_menu(3, p_farmer_id => &v_fid);
