
## Quick Start

### Backend Setup (Django)
```bash
cd backend
pip install -r requirements.txt
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver

#FOR FRONTEND IN DIFFERENT TERMINAL

cd frontend
npm install
npm start