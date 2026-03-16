import React, { useState, useEffect } from 'react';
import { useAuth } from '../../context/AuthContext';
import { getBooks, getCategories } from '../../services/api';

function Dashboard() {
  const { user, logout } = useAuth();
  const [books, setBooks] = useState([]);
  const [categories, setCategories] = useState([]);
  const [searchTerm, setSearchTerm] = useState('');
  const [categoryFilter, setCategoryFilter] = useState('');
  const [availableOnly, setAvailableOnly] = useState(false);

  useEffect(() => {
    fetchBooks();
    fetchCategories();
  }, [searchTerm, categoryFilter, availableOnly]);

  const fetchBooks = async () => {
    const params = new URLSearchParams();
    if (searchTerm) params.append('search', searchTerm);
    if (categoryFilter) params.append('category', categoryFilter);
    if (availableOnly) params.append('available_only', 'true');

    const res = await getBooks(`?${params.toString()}`);
    if (res.ok) setBooks(res.data.results || res.data); // Handle pagination
  };

  const fetchCategories = async () => {
    const res = await getCategories();
    if (res.ok) setCategories(res.data);
  };

  const handleLogout =() => {
    logout();
    window.location.href ='/login';
  };

//delete book function only for librarian
  const handleDeleteBook = async (bookId, bookTitle) => {
    if (window.confirm(`Are you sure you want to delete "${bookTitle}"?`)) {
      try {
        const response = await fetch(`http://localhost:8000/api/inventory/books/${bookId}/`, {
          method: 'DELETE',
          headers: {
            'Authorization': `Bearer ${localStorage.getItem('access_token')}`
          }
        });
        
        if (response.ok) {
          alert('Book deleted successfully');
          fetchBooks(); // Refresh the list
        }
      } catch (error) {
        console.error('Error deleting book:', error);
      }
    }
  };

  return (
    <div style={{ padding: '20px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
        <h1>Welcome, {user?.username} ({user?.role})</h1>

                <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          
          {user?.role === 'librarian' && (
            <>
              <button 
                onClick={() => window.location.href = '/books/manage'}
                style={{ padding: '8px 15px', background: '#28a745', color: 'white', border: 'none', borderRadius: '4px' }}
              >
                Manage Books
              </button>
              <button 
                onClick={() => window.location.href = '/audit-logs'}
                style={{ padding: '8px 15px', background: '#17a2b8', color: 'white', border: 'none', borderRadius: '4px' }}
              >
                View Audit Logs
              </button>
            </>
          )}
        <button 
          onClick={handleLogout}
          style={{ padding: '8px 15px', background: '#dc3545', color: 'white', border: 'none', borderRadius: '4px' }}
        >
          Logout
        </button>
        </div>
        </div>

      {user?.role === 'librarian' && (
        <div style={{ 
          background: '#e7f3ff', 
          padding: '10px', 
          borderRadius: '5px', 
          marginBottom: '15px',
          borderLeft: '4px solid #007bff'
        }}>
          <strong>Librarian Access:</strong> You can manage books and view audit logs.
        </div>
      )}




      <div style={{ marginBottom: '20px' }}>
        <input
          type="text"
          placeholder="Search by title, author, ISBN..."
          value={searchTerm}
          onChange={(e) => setSearchTerm(e.target.value)}
          style={{ padding: '8px', width: '300px' }}
        />
        
        <select 
          onChange={(e) => setCategoryFilter(e.target.value)}
          style={{ marginLeft: '10px', padding: '8px' }}
        >
          <option value="">All Categories</option>
          {categories.map(cat => (
            <option key={cat.id} value={cat.id}>{cat.name}</option>
          ))}
        </select>

        <label style={{ marginLeft: '10px' }}>
          <input
            type="checkbox"
            checked={availableOnly}
            onChange={(e) => setAvailableOnly(e.target.checked)}
          />
          Available Only
        </label>
      </div>

      <div>
        <h2>Books</h2>
        {books.length === 0 ? (
          <p>No books found</p>
        ) : (
          <ul>
            {books.map(book => (
              <li key={book.id} style={{ marginBottom: '10px' }}>
                <strong>{book.title}</strong> by {book.author}<br/>
                Category: {book.category_name || book.category}<br/>
                Status: {book.status} | Available: {book.available_quantity}

                                  {user?.role === 'librarian' && (
                    <button 
                      onClick={() => handleDeleteBook(book.id, book.title)}
                      style={{ 
                        padding: '5px 10px', 
                        background: '#dc3545', 
                        color: 'white', 
                        border: 'none', 
                        borderRadius: '3px',
                        fontSize: '0.9em'
                      }}
                    >
                      Delete
                    </button>
                  )}
              </li>
            ))}
          </ul>
        )}
      </div>

    </div>
    
  );


}
export default Dashboard;