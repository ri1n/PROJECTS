import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';


function LoginForm() {
  const [form, setForm] = useState({username: "", password: ""});

  const[loading,setLoading] = useState(false);
  const[error, setError] = useState("");
  const navigate = useNavigate();

  const { login } = useAuth();


  const handleChange=(e) => {
    const{name,value} = e.target;
    setForm(prev =>({

        ...prev,
        [name]: value
    }));
    setError("");
  };


  const handleSubmit = async (e) => {
    e.preventDefault();

    setLoading(true);
    setError("");

    try {
      
      const result = await login(form.username, form.password);
      
      if (result.success) {
        console.log('Login successful!');
        navigate('/dashboard');
      } else {
        setError(result.error || "Login failed. Check your credentials");
      }
    } catch (err) {
      setError(err.message || "Login failed. Check your credentials");
      console.error('Login error:', err);
    } finally {
      setLoading(false);
    }
  };


return(
  <div style={{ padding: '40px', maxWidth: '400px', margin: '0 auto' }}>
    <h2>Login</h2>
    
    <form onSubmit={handleSubmit}>
      {error && <div style={{color: 'red', marginBottom: '15px'}}>{error}</div>}
      
      <div style={{marginBottom:'15px'}}>
        <input
          name="username"
          type="text"
          placeholder="Username"
          value={form.username}
          onChange={handleChange}
          style={{width:'100%',padding:'10px'}}
          disabled={loading}
          required
        />
      </div>
      
      <div style={{marginBottom:'15px'}}>
        <input
          name="password"
          type="password"
          placeholder="Password"
          value={form.password}
          onChange={handleChange}
          style={{width:'100%',padding:'10px'}}
          disabled={loading}
          required
        />
      </div>
      
      <button 
        type="submit" 
        style={{width:'100%',padding:'10px', backgroundColor: '#007bff', color: 'white', border: 'none'}}

      disabled={loading}
      >
        {loading ? "Logging in...": "Login"}  
      </button>
    </form>
  </div>
);
}

export default LoginForm;