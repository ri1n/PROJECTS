import React, { useState } from 'react';

function BookManagement() {
  const [form, setForm] = useState({title: '', author: '', isbn: '', quantity: 1});

  const handleSubmit = (e) => {
    e.preventDefault();
    alert(`Would create book: ${form.title}`);

  };

  return (
    <div style={{padding: '20px'}}>
      <h2>Manage Books</h2>
      <form onSubmit={handleSubmit} style={{marginBottom: '30px'}}>
        <input placeholder="Title" value={form.title} onChange={e => setForm({...form, title: e.target.value})} style={{display: 'block', margin: '10px 0', padding: '8px'}}/>
        <input placeholder="Author" value={form.author} onChange={e => setForm({...form, author: e.target.value})} style={{display: 'block', margin: '10px 0', padding: '8px'}}/>
        <input placeholder="ISBN" value={form.isbn} onChange={e => setForm({...form, isbn: e.target.value})} style={{display: 'block', margin: '10px 0', padding: '8px'}}/>
        <input type="number" placeholder="Quantity" value={form.quantity} onChange={e => setForm({...form, quantity: e.target.value})} style={{display: 'block', margin: '10px 0', padding: '8px'}}/>
        <button type="submit" style={{padding: '10px 20px', background: '#28a745', color: 'white', border: 'none'}}>Add Book</button>
      </form>
      <p>Book list/edit/delete would go here...</p>
    </div>
  );
}
export default BookManagement;