
import ProtectedRoute from './components/shared/ProtectedRoute';
import {BrowserRouter as Router, Routes, Route} from 'react-router-dom';
import { Navigate } from 'react-router-dom';
import Login from './components/auth/Login';
import { AuthProvider } from './context/AuthContext';
import Dashboard from './components/dashboard/Dashboard';


import AuditLog from './components/dashboard/AuditLog';
import BookManagement from './components/inventory/BookManagement';

function App() {
  return (
    <AuthProvider>
    <Router>
      <div className="App">
        <Routes>
          <Route path="/login" element={<Login />} />
          <Route path="/dashboard" element={
            <ProtectedRoute allowedRoles={['student','librarian']}><Dashboard/></ProtectedRoute>
            } />
            <Route path="/" element={<Navigate to="/login" replace />} />
            <Route path="/audit-logs" element={<ProtectedRoute allowedRoles={['librarian']}>
              <AuditLog/>
            </ProtectedRoute>}/>
            <Route path="/books/manage" element={<ProtectedRoute allowedRoles={['librarian'
              
            ]}>
              <BookManagement/>
            </ProtectedRoute>
            }/>
          
          
        </Routes>

      </div>
    </Router>
    </AuthProvider>
  );
}

export default App;