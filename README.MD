Smart Fire Risk Monitoring and Emergency Management System (Fire Guard)

 1. Project Description

Fire Guard is a web-based system developed to support fire risk monitoring and emergency management in buildings and commercial markets in Rwanda.

The system helps users identify fire hazards, monitor building safety conditions, manage fire incidents, track fire-fighting equipment, and review safety reports.

It uses an Oracle database, PL/SQL, Java, and an AI assistant to support fire safety monitoring and decision-making.

 2. Project Objectives

- Identify and monitor fire hazards in buildings.
- Record and manage fire incidents.
- Monitor safety inspections and their results.
- Track fire-fighting equipment and expiry dates.
- Generate alerts when certain fire safety conditions occur.
- Maintain an audit history of important database changes.
- Provide reports to support fire risk assessment.
- Use AI to answer questions based on available system data.

 3. Technologies Used

| Technology | Purpose |
|---|---|
| Oracle Database 21c XE | Database management |
| PL/SQL | Business rules, packages and triggers |
| Java | Backend web application |
| HTML and CSS | User interface |
| JDBC | Java-to-Oracle connection |
| Groq AI API | AI assistant integration |
| Rwanda NISR data | Supporting statistical data |

 4. System User Roles

The system supports five user roles:

1. **Administrator:** Manages and monitors the overall system.
2. **Building Manager:** Monitors building information and safety conditions.
3. **Fire Safety Officer:** Manages inspections and monitors fire hazards.
4. **Emergency Responder:** Monitors fire incidents and emergency responses.
5. **Trader:** Accesses relevant fire safety information and hazard reporting pages.

Access to system pages is controlled according to user roles.

 5. Main System Features

- User authentication and role-based access.
- Building and shop management.
- Fire hazard monitoring.
- Fire incident management.
- Safety inspection records.
- Fire equipment monitoring.
- Automatic fire alerts.
- Emergency response tracking.
- Audit log records.
- Fire risk and analytical reports.
- AI-powered assistant connected to Oracle data.

 6. Database Implementation

The system uses Oracle Database 21c XE.

Main database tables include:

- APP_USERS
- BUILDINGS
- SHOPS
- HAZARD_REPORTS
- FIRE_INCIDENTS
- FIRE_EQUIPMENT
- SAFETY_INSPECTIONS
- FIRE_ALERTS
- EMERGENCY_RESPONSES
- FIRE_AUDIT_LOG

PL/SQL packages and triggers implement business rules, automatic alerts, emergency response creation, equipment expiry monitoring, and audit logging.

The system also uses analytical views to support reporting and fire risk assessment.

 7. Rwanda Dataset

The project uses supporting aggregate data from the Rwanda Establishment Census 2023 provided by the National Institute of Statistics of Rwanda (NISR).

Dataset source: https://microdata.statistics.gov.rw/

The dataset supports statistical analysis of establishments in Rwanda. It is used as supporting information and is not treated as live fire incident data.

8. Installation and Execution

 Requirements

- Oracle Database 21c XE
- Java Development Kit (JDK)
- Oracle JDBC driver (ojdbc11.jar)
- A web browser
- Groq API key for the AI assistant

 Running the Application

1. Install and configure Oracle Database.
2. Execute the project SQL scripts to create the database objects and sample data.
3. Configure the Java database connection.
4. Make sure the Oracle JDBC driver is available in the `lib` folder.
5. Configure the `GROQ_API_KEY` environment variable if using the AI assistant.
6. Open Command Prompt in the project directory.

Compile the Java application:

bat
javac -cp "lib\ojdbc11.jar" -d src src\FireWebServer.java
```

Run the application:

bat
java -cp "src;lib\ojdbc11.jar" FireWebServer
```

Open the application in a browser:

text
http://localhost:8080
```

Note: The database connection settings, SQL script execution order, and required database privileges must be configured according to the project environment.

 9. AI Assistant

Fire Guard includes an AI assistant integrated with the Groq API.

The assistant can answer questions using relevant information retrieved from the Oracle database. Its responses support understanding of fire risks, hazards, inspections, incidents, equipment conditions, and alerts.

The AI assistant is designed to provide information and recommendations. It does not replace emergency services or professional fire safety inspections.

 10. Testing

The project was tested through:

- User authentication tests.
- Role-based access tests.
- Database constraint tests.
- PL/SQL package tests.
- Automatic trigger tests.
- Fire alert generation tests.
- Equipment expiry tests.
- Audit log tests.
- Java application compilation and execution.
- AI assistant response tests.

11. Conclusion

Fire Guard provides a centralized approach to monitoring fire safety information and supporting emergency management.

By combining Oracle Database, PL/SQL, Java, and AI integration, the project demonstrates how technology can support the identification of fire risks and improve fire safety monitoring in Rwanda.

---

Project: Smart Fire Risk Monitoring and Emergency Management System  
System Name: Fire Guard  
Database: Oracle Database 21c XE  
Application: Java Web Application