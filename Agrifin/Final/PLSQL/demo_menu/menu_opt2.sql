ACCEPT v_listing_price NUMBER PROMPT 'Enter harvest listing price: '
ACCEPT v_benchmark_price NUMBER PROMPT 'Enter WFP benchmark price: '

BEGIN
    agrifin_demo_pkg.test_br2_harvest_price(
        &v_listing_price,
        &v_benchmark_price
    );
END;
/
