# FINAL PROJECT

# Smart Social Media Engagement Pattern Analysis and Prediction System

**Student** — ISIMBI KABERA Ghislaine  
**Student ID** — 28036  
**Course** — INSY 8311 Database Development with PL/SQL  


## 1. Problem

Businesses and organizations use social media to promote their services, but
they may struggle to understand which posts attract the most interaction.
This project uses Oracle and PL/SQL to study past posts about artificial
intelligence. The results will help analysts and marketing managers compare
posting times, hashtags, and languages, and estimate future engagement.

## 2. Users and roles


1. Administrator - Manage user access, approve imports, and review rejected records and audit history. 
2. Social Media Analyst - Analyze tweets and hashtags, generate reports, and run predictions. 
3. Marketing Manager - View reports and forecasts and use the results to plan content. 

## 3. Dataset

The project uses historical AI-related tweets. The public dataset is available
from [Harvard Dataverse](https://doi.org/10.7910/DVN/NHLFJI).

The working file, `tweets_ai_sample.csv`, contains **19,997 CSV records**.
It includes tweet IDs, posting dates and times, tweet text, languages,
hashtags, likes, retweets, and replies. The sample covers January 26–31, 2017.
A longer date range is planned for comparing the prediction methods.

## 4. Business rules

1. Each clean tweet must have a unique tweet ID.
2. Each clean tweet must have a valid posting date and time.
3. Likes, retweets, and replies must be nonnegative whole numbers.
4. Rejected rows must keep their original data and a reason for rejection.
5. Only active administrators may manage user access and approve imports.
6. Only approved batches may be processed.
7. Analysts may generate reports and predictions. Marketing managers may view
   the results. Neither role may change the original tweet records.
8. Engagement is calculated as likes + retweets + replies.

## 5. Questions the system will answer

1. Which tweets received the highest total engagement?
2. Which hashtags were associated with the most likes and retweets?
3. How did engagement vary by posting date and hour?
4. Which languages had the highest average engagement?
5. How did average engagement change over time?
6. What average engagement per tweet can we predict for the next day?

## 6. Expected outcome

The system will provide clean tweet data, an import and rejection report,
engagement charts, and a prediction based on historical activity. It will
compare a previous-day forecast with a moving-average forecast and save the
result in Oracle. The final project will also let users ask questions in
plain English and receive answers based on the system's data.