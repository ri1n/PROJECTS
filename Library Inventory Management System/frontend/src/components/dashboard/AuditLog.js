import React, { useState, useEffect } from 'react';
import { useAuth } from '../../context/AuthContext';

function AuditLog() {
  const [logs, setLogs] = useState([]);
  const [loading, setLoading] = useState(true);
  const { user } = useAuth();



  useEffect(() => {
    fetchAuditLogs();
  }, []);


  const fetchAuditLogs = async () => {
    try {
      const response = await fetch('http://localhost:8000/api/audit/audit-logs/', {
        headers: {
          'Authorization': `Bearer ${localStorage.getItem('access_token')}`
        }

      });
      if (response.ok) {
        const data = await response.json();
        setLogs(data.results || data);
      }
    } catch (error) {
      console.error('Error fetching audit logs:', error);
    } finally {
      setLoading(false);
    }
  };


  return (
    <div style={{ padding: '20px' }}>
      <h2>Audit Logs</h2>
      {loading ? <p>Loading...</p> : (
        <table style={{ width: '100%', borderCollapse: 'collapse' }}>
          <thead>
            <tr>
              <th>Timestamp</th>
              <th>User</th>
              <th>Action</th>
              <th>Model</th>
              <th>Description</th>
            </tr>
          </thead>
          <tbody>
            {logs.map(log => (
              <tr key={log.id}>
                <td>{new Date(log.timestamp).toLocaleString()}</td>
                <td>{log.username || 'System'}</td>
                <td>{log.action}</td>
                <td>{log.model_name}</td>
                <td>{log.description}</td>
              </tr>
            ))}
          </tbody>
        </table>

      )}


        </div>
  );
}

export default AuditLog;