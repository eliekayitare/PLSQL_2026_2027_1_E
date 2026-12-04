ACCEPT v_fid NUMBER PROMPT 'Enter Farmer ID: '

EXEC agrifin_menu(4, p_farmer_id => &v_fid);
