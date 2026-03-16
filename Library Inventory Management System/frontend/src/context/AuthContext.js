// src/context/AuthContext.js
import { createContext, useContext, useEffect, useState } from 'react';

const AuthContext = createContext();

export const AuthProvider = ({ children }) => {
const [user, setUser] = useState(null); 

const [loading, setLoading] = useState(true);

useEffect(() => {
    const checkAuth = async () => {
    const token = localStorage.getItem('access_token');
    if (token) {
        try {const response = await fetch('http://localhost:8000/api/user/profile/', {headers:{'Authorization': `Bearer ${token}`
        }
    });
      if (response.ok) {
        const profileData = await response.json();
        setUser({username:profileData.username, role: profileData.is_staff? 'librarian':'student'});
    
      
    
    }else {
        console.warn('profile fetch failed, using default user');
        setUser({username:'user',role:'student'});
    }
} catch (error){
    console.error('Error fetching user profile:', error);
    setUser({username:'user',role:'student'});
    }
    }
    setLoading(false);
};
checkAuth();
}, []);


const login = async(username , password) =>{
    try {
        //for debugging
        console.log('AuthContext.login called with:',{username,password});



    const response = await fetch('http://localhost:8000/api/token/', {method: 'POST', headers: {'Content-Type':'application/json'}, body:JSON.stringify({

        username: username,
        password:password})
    });

    //debugging response
    console.log('Login response status:',response.status);
    const responseText = await response.text();
    console.log('Login response:', responseText);




    if (!response.ok){
        throw new Error('login failed - status:'+response.status);
}
const data = JSON.parse(responseText);

localStorage.setItem('access_token', data.access);
localStorage.setItem('refresh_token',data.refresh);


//LOOK AT THIS PART
    const profileRes = await fetch('http://localhost:8000/api/user/profile/', {
      headers: {
        'Authorization': `Bearer ${data.access}`
      }
    });

    if (profileRes.ok) {
      const profileData = await profileRes.json();
      setUser({
        username: profileData.username,
        role: profileData.is_staff ? 'librarian' : 'student' 
      });
    } else {
      
      setUser({ 
        username: username,
        role: 'student' // default role
      });
    }

return {success:true};
    }catch (error){
        console.error('login error', error);
        return{success:false,error:error.message};
    }
};

const logout = () =>{
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    setUser(null);
};


return(
    <AuthContext.Provider value={{user, login, logout,loading, setUser}}>
        {children}
    </AuthContext.Provider>

);
};

export const useAuth = () => useContext(AuthContext);