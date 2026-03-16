from flask_wtf import FlaskForm
from wtforms import StringField, PasswordField, SubmitField
from wtforms.validators import DataRequired, Length
from flask import Flask, render_template, send_from_directory
from flask_wtf.csrf import CSRFProtect
from flask import Flask, render_template, request, redirect, session, flash, url_for, abort
from flask_sqlalchemy import SQLAlchemy
from werkzeug.security import generate_password_hash, check_password_hash
from cryptography.fernet import Fernet
import os
from werkzeug.utils import secure_filename

app = Flask(__name__)
app.secret_key = 'supersecretkey' # Required for CSRF token generation
# Enable CSRF protection globally
csrf = CSRFProtect(app)

app.config['SQLALCHEMY_DATABASE_URI'] = 'sqlite:///users.db' # Use SQLite
db = SQLAlchemy(app)

UPLOAD_FOLDER = os.path.join(os.getcwd(), 'uploads') #defines the uploads file path
os.makedirs(UPLOAD_FOLDER, exist_ok=True)

app.config['UPLOAD_FOLDER'] = UPLOAD_FOLDER


                         
class User(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    username = db.Column(db.String(80), nullable=False, unique=True)
    password_hash = db.Column(db.String(256), nullable=False, unique=True)
    role = db.Column(db.String(10), nullable=False)
    encryption_key = db.Column(db.String(256), nullable=False)

    def __repr__(self):
        return f'<User {self.username}>'

class Task(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    title = db.Column(db.String(100), nullable=False)
    description = db.Column(db.String(300), nullable=False)
    assigned_to = db.Column(db.String(80), nullable=False)
    status = db.Column(db.String(20), default='pending')
    archived = db.Column(db.Boolean, default=False)
    filename = db.Column(db.String(256))


class LoginForm(FlaskForm):
    username = StringField('Username', validators=[DataRequired(), Length(min=3, max=25)])
    password = PasswordField('Password', validators=[DataRequired()])
    submit = SubmitField('Login')



with app.app_context():
    db.create_all()



#TO CREATE A DUMMY MANAGER
@app.route('/create_dummy_manager')
def create_dummy_manager():
   existing = User.query.filter_by(username='manager1').first()
   if existing:
       return "Manager already exists!"
   
   encryption_key = Fernet.generate_key().decode()
   manager = User(username='manager1', password_hash=generate_password_hash('password123'), role='manager', encryption_key=encryption_key)
   db.session.add(manager)
   db.session.commit()
   return "Dummy manager created!"


@app.route('/login', methods=['GET', 'POST'])
def login():
    form = LoginForm()
    if form.validate_on_submit():
        user = User.query.filter_by(username=form.username.data).first()
        if user and check_password_hash(user.password_hash, form.password.data):
            session['username'] = user.username
            session['role'] = user.role
            return redirect('/dashboard')
        
        else:
            return "Invalid Credentials!"
        
    return render_template('login.html', form=form)


@app.route('/create_user', methods=['POST', 'GET'])      #CHANGE SO ONLY MANAGER
def create_user():
    if session.get('role') !='manager':
        return "Access denied!", 403
    
    if request.method =='POST':
        role = request.form['role']
        username = request.form['username']
        password = request.form['password']
        confirm_password = request.form['confirm_password']

        if password !=confirm_password:
            flash("Passwords do not match! Please try again.", "error")
            return redirect(url_for('create_user'))

        existing_user = User.query.filter_by(username=username).first()
        if existing_user:
            flash("Username already exists.", "error")
            return redirect(url_for('create_user'))

        encryption_key = Fernet.generate_key().decode()
        new_user = User(username=username, password_hash=generate_password_hash(password), role=role, encryption_key=encryption_key)
        db.session.add(new_user)
        db.session.commit()

        flash(f"New user {new_user.username} added!", "success")
    
    return render_template('create_user.html')


@app.route('/')
def home():
    return redirect('/login')

@app.route('/create_task', methods=['POST', 'GET'])
def create_task():
    if session.get('role') != 'manager':
        return "Access denied!", 403

    if request.method == 'POST':
        title = request.form['title']
        description = request.form['description']
        assigned_to = request.form['assigned_to']

        user = User.query.filter_by(username=assigned_to).first()
        if not user:
            flash("User does not exist", "error")     #similar to creating user
            return redirect(url_for('create_task'))

        new_task = Task(title=title, description=description, assigned_to=assigned_to)
        db.session.add(new_task)
        db.session.commit()

        flash(f"Task '{title}' assigned to {assigned_to}.", "success")
        return redirect(url_for('dashboard'))
    
    users = User.query.all()
    return render_template('create_task.html', users=users)

@app.route('/dashboard')
def dashboard():
    if 'username' not in session:
        return redirect('/login')

    username = session['username']
    role = session['role']

    if role == 'manager':
        tasks = Task.query.all()  # Managers see all tasks
    else:
        tasks = Task.query.filter_by(assigned_to=username).all()  # Members see their own


    uploaded_files = os.listdir(app.config['UPLOAD_FOLDER'])

    return render_template('dashboard.html', tasks=tasks, username=username, role=role, files=uploaded_files)


@app.route('/logout')
def logout():
    session.clear()
    return redirect('/login')

@app.route('/update_status/<int:task_id>', methods=['POST'])
def update_status(task_id):
    if 'username' not in session:
        return redirect('/login')
    
    task = Task.query.get_or_404(task_id)
    new_status = request.form.get('status')


    if session.get('role') == 'manager' or (session.get('username') == task.assigned_to):
        task.status = new_status
        db.session.commit()
        flash('Task status updated', 'success')

    else:
        abort(403)

    return redirect(url_for('dashboard'))

@app.route('/archive_task/<int:task_id>', methods=['POST'])
def archive_task(task_id):
    if session.get('role') !='manager':
        abort(403)

    task = Task.query.get_or_404(task_id)
    task.archived = True
    db.session.commit()
    flash('Task archived.', 'success')
    return redirect(url_for('dashboard'))

@app.route('/upload/<int:task_id>', methods=['POST'])
def upload_file(task_id):
    if 'username' not in session:
        return redirect('/login')


    file = request.files.get('file')
    if not file:
        flash('No file selected', 'error')
        return redirect(url_for('dashboard'))

    filename = secure_filename(file.filename)
    prefixed_filename = f"{task_id}_{filename}"
    save_path = os.path.join(app.config['UPLOAD_FOLDER'], prefixed_filename)
    file.save(save_path)


    flash(f'File uploaded for task {task_id}', 'success')
    return redirect(url_for('dashboard'))


@app.route('/uploads/<filename>')
def uploaded_file(filename):
    return send_from_directory(app.config['UPLOAD_FOLDER'], filename)

if __name__ == '__main__':
    app.run(debug=True)