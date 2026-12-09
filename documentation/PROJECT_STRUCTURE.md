 FIRE GUARD – PROJECT STRUCTURE

The Fire Guard project is organized into the following directories:

| Folder/File | Description |
|---|---|
| `src/` | Contains the Java source code for the web application. |
| `lib/` | Contains external libraries required by the application, including the Oracle JDBC driver. |
| `web/` | Contains web application resources and interface files. |
| `data/` | Contains processed Rwanda statistical data and CSV files. |
| `sql/` | Contains Oracle SQL and PL/SQL scripts used to create and manage the database. |
| `documentation/` | Contains project supporting documents and user instructions. |
| `reports/` | Contains the project report, screenshots, and testing evidence. |
| `README.md` | Provides an overview of the project, its features, technologies, and execution instructions. |

 Main Application

The main Java application is:

`src/FireWebServer.java`

It handles web requests, user authentication, database communication, role-based access, and AI assistant integration.

 Database

The Oracle database contains the project's tables, constraints, PL/SQL packages, triggers, and analytical views.

Supporting Data

The `data/` directory contains processed aggregate data from the Rwanda Establishment Census 2023.

 Documentation

The `documentation/` directory contains guides explaining the project, its data, database setup, and system usage.