-- Filtering for students using the specified email domain who enrolled from January 1, 2024 onwards, sequenced chronologically
select first_name, last_name, enrollment_date 
from students 
where email like  '%@email.com' 
  and enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD') 
order by  enrollment_date ASC;

