README FILE FOR THE POSTGRESQL CONFIG FILES
PURPOSE:
These files secure the DataGuard Retail database to meet GDPR and security requirements

Files:
pg_hba.conf - controls who can connect to database (auth rules)
postgresql.conf - main database server security and logging settings
server.crt and server.key - SSL certificates for encrypted connection (replace with actual)

Installation
Place files in PostgreSQL config directory
(typically /etc/postgresql/{version}/main/)

set proper permissions: chmod600 server.key

restart PostgreSQL: sudo systemctl restart postgresql



Key security features:
All remote connections require SSL encryption
Principle of least privilege is enforced
Comprehensive logging for GDPR compliance
Timeouts in place to prevent resource exhaustion attacks

Testing:
import the provided SQL dump after applying configs.
The system will:
Require SSL for non-local connections
Log all access and modifications in the audit log
Enforce RBAC








For executable: Database is dropped in the executable, so IM.sql is not used but is included anyway

Attached is also the development sql, the file i initially developed the schema on