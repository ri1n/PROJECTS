import tkinter as tk
from tkinter import ttk
from tkinter import scrolledtext
import matplotlib.pyplot as plt
from tkinter import *
from tkcalendar import Calendar
import datetime
import string
from PIL import Image, ImageChops, ImageFilter, ImageStat
import numpy as np
from matplotlib.backends.backend_tkagg import FigureCanvasTkAgg
from tkinter import filedialog, messagebox
import os
#function for output of the form
def form():
    name = name_entry.get("1.0", tk.END)
    date_taken_entry = date_taken.get_date()
    date_submitted_entry = date_submitted.get_date()
    photographer = photographer_entry.get("1.0", tk.END)
    description = description_entry.get("1.0", tk.END)
    print(f"Name of photo: {name} Date taken: {date_taken_entry} Date submitted: {date_submitted_entry} Photographer: {photographer} Description: {description}")
    window.destroy()
#max character count functions
def description_char_count(event):
    count = len(description_entry.get("1.0", "end-1c"))
    if event.keysym in ["BackSpace", "Delete", "Left", "Right"]:
        return None
    if count >= DESCRIPTION_CHAR_LIMIT:
        return "break"
def name_char_count_and_alphabet(event):
    count = len(name_entry.get("1.0", "end-1c"))
    if event.keysym in ["BackSpace", "Delete", "Left", "Right"]:
        return None
    if count >= NAME_CHAR_LIMIT:
        return "break"
    if not event.char.isalpha() and event.char != " ":
        return "break"
def photographer_char_count_and_alphabet(event):
    count = len(photographer_entry.get("1.0", "end-1c"))
    if event.keysym in ["BackSpace", "Delete", "Left", "Right"]:
        return None
    if count >= NAME_CHAR_LIMIT:
        return "break"
    if not event.char.isalpha() and event.char != " ":
        return "break"

window = tk.Tk()
current_date = datetime.datetime.now().date()
NAME_CHAR_LIMIT = 40
DESCRIPTION_CHAR_LIMIT = 250

window.title("Entry form")
#Name of photo
ttk.Label(window, text="Name of photo", font=("Times New Roman", 15)).grid(column=0, row=0) 
name_entry = tk.Text(window, wrap=tk.WORD, width=40, height=1, font=("Times New Roman", 15)) 
name_entry.grid(column=0, row=2, pady=5, padx=10)
#key checks for max char limit and alphabet
name_entry.bind("<KeyPress>", name_char_count_and_alphabet)



#Date taken
ttk.Label(window, text="Date taken", font=("Times New Roman", 15)).grid(column=0, row=4)
date_taken = Calendar(window, selectmode = 'day')
date_taken.config(maxdate=current_date)
date_taken.selection_set(current_date)
date_taken.grid(column=0, row=5, pady=5, padx=10)
#Date submitted
ttk.Label(window, text="Date of submission", font=("Times New Roman", 15)).grid(column=0, row=15) 
date_submitted = Calendar(window, selectmode = 'day')
date_submitted.config(maxdate=current_date)
date_submitted.selection_set(current_date)
date_submitted.grid(column=0, row=16, pady=5, padx=10) 
#Photographer
ttk.Label(window, text="Photographer", font=("Times New Roman", 15)).grid(column=0, row=17)
photographer_entry = tk.Text(window, wrap=tk.WORD, width=40, height=1, font=("Times New Roman", 15)) 
photographer_entry.grid(column=0, row=18, pady=5, padx=10)
photographer_entry.bind("<KeyPress>", photographer_char_count_and_alphabet)



#Description
ttk.Label(window, text="Description (250 chars max)", font=("Times New Roman", 15)).grid(column=0, row=19)
description_entry = scrolledtext.ScrolledText(window, wrap=tk.WORD, width=38, height=4, font=("Times New Roman", 15)) 
description_entry.grid(column=0, row=20, pady=5, padx=10)

description_entry.bind("<KeyPress>", description_char_count)


form_button = tk.Button(window, text="Submit", command=form)
form_button.grid(pady=5)

# placing cursor in text area 
name_entry.focus() 
window.mainloop()




#image processing

#global variables for error checking
file_path = None
image_array = None
image = None
save_image = None

allowed_extensions = [".jpg", ".png"]
#importing file
def import_file():
    global file_path, image_array, image
    file_path = filedialog.askopenfilename(title="Select a file", filetypes=[("JPEG/PNG", "*.jpg;*.png"), ("All files", "*.*")])

    if file_path:
        file_extension = os.path.splitext(file_path)[1]

        if file_extension not in allowed_extensions:
            messagebox.showerror("Invalid File", f"The file extension {file_extension} is not a JPEG or PNG")
    
        else:
            print(file_path)
            image = Image.open(file_path) #replace with your image path
            image_array = np.array(image) # numpy array

            display_original_image(file_path)
    

# function to display the original image
def display_original_image(file_path):

    print("Image shape:", image_array.shape) #Check the dimensions (height, width, 3 for RGB)

    original.set_visible(True)

    im = image.convert("RGB")
    stat = ImageStat.Stat(im)
    if sum(stat.sum)/3 == stat.sum[0]:
        original.imshow(image_array, cmap="gray")
        original.set_title("Original Image")
        original.axis("off")
        canvas.draw()

    else:
        original.imshow(image_array, cmap=None)
        original.set_title("Original Image")
        original.axis("off")
        canvas.draw()

#generic function to run the process functions
def processed_image_function(process_function, title = "Processed Image", cmap=None):
    global image_array, save_image
    if image_array is None:
        messagebox.showerror("Error!", "Please upload a picture first!")
        return
    else:
        output.set_visible(True)
        processed_image = process_function(image_array)
        if len(image_array.shape) == 2:
            output.imshow(processed_image, cmap="gray", vmin=0, vmax=255)
            output.set_title(title)
            output.axis("off")
            save_image = Image.fromarray(processed_image) #pillow format
            canvas.draw()
        else:
            output.imshow(processed_image, cmap=cmap, vmin=0, vmax=255)
            output.set_title(title)
            output.axis("off")
            save_image = Image.fromarray(processed_image) #pillow format
            canvas.draw()


def grayscale(image_array):
    #Convert to greyscale by averaging the R, G, B channels
    return np.mean(image_array, axis=2).astype(np.uint8) # Average alon the color axis

def image_blurring(image_array):
    blurriness = blur_slider.get()

    blurred_image = image.filter(ImageFilter.GaussianBlur(blurriness))
    blurred_image_array = np.array(blurred_image)
    return blurred_image_array

def image_inversion(image_array):
    inverted_image= ImageChops.invert(image)
    inverse_image_array = np.array(inverted_image)

    return inverse_image_array

image_window = tk.Tk()

fig, (original, output) = plt.subplots(1, 2, figsize=(10, 5))

#hiding the grids
original.set_visible(False)
output.set_visible(False)

canvas = FigureCanvasTkAgg(fig, master=image_window)
canvas.get_tk_widget().pack()
canvas.draw()

#function for saving the processed image
def savefile():
    global save_image
    if save_image is None:
        messagebox.showerror("Error! ", "Please process the image first!")
        return
    else:
    
        filename = filedialog.asksaveasfilename(title="Download file", defaultextension=".jpg", filetypes=[("JPEG", "*.jpg"), ("PNG", "*.png")])
        if not filename:
            return
        
        file_extension = os.path.splitext(filename)[1].lower()

        if file_extension == ".jpg":
            save_image.save(filename, format="JPEG")
        elif file_extension == ".png":
            save_image.save(filename, format="PNG")
        else:
            messagebox.showerror("Error!", "Unsupported file extension!")


image_window.title("Image processing tool")


#buttons
import_button = tk.Button(image_window, text="Import File", command=import_file)
import_button.pack(padx=10, side=tk.LEFT)
download_button = tk.Button(image_window, text = "Download file", command=savefile)
download_button.pack(padx=10, side=tk.RIGHT)


grayscale_button = tk.Button(image_window, text="Grayscale", height=2, command = lambda: processed_image_function(grayscale, title = "Grayscale", cmap = "gray"))
grayscale_button.pack(pady=10, side=tk.TOP, anchor="center")

blur_frame = tk.Frame(image_window)
blur_frame.pack(pady = 10, side=tk.TOP, anchor="center")

blurring_button = tk.Button(blur_frame, text="Image Blurring", height=2, command = lambda: processed_image_function(image_blurring, title = "Image Blurring", cmap = None))
blurring_button.pack(pady=10, side=tk.LEFT, anchor="center")

blur_slider = tk.Scale(blur_frame, from_=0, to=10, orient=HORIZONTAL)
blur_slider.pack(pady=10, side=tk.RIGHT, anchor="center")

inversion_button = tk.Button(image_window, text="Image Inversion", height=2, command = lambda: processed_image_function(image_inversion, title = "Image Inversion", cmap = None))
inversion_button.pack(pady=10, side=tk.TOP, anchor="center")


def closing_window():
    plt.close(fig) #closes matplotlib plot
    image_window.destroy()

image_window.protocol("WM_DELETE_WINDOW", closing_window)


image_window.mainloop()