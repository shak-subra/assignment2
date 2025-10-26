import UIKit
import CoreData

class DishListViewController: UITableViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    
    var dishes: [Dish] = []
    var groupedDishes: [String: [Dish]] = [:]
    var sectionTitles: [String] = []
    var selectedDishes: Set<IndexPath> = []
    var isMultiDeleteMode = false
    var pendingImageData: Data?
    
    let context = (UIApplication.shared.delegate as! AppDelegate).persistentContainer.viewContext
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Dish Management"
        setupUI()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchDishes()
    }
    
    // MARK: - Setup UI
    func setupUI() {
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addDishTapped)),
            UIBarButtonItem(title: "Delete", style: .plain, target: self, action: #selector(toggleMultiDelete))
        ]
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "DishCell")
    }
    
    // MARK: - Add Dish
    @objc func addDishTapped() {
        // Show choice: Add with image or without
        let choiceAlert = UIAlertController(title: "Add Dish",
                                           message: "Would you like to add a photo?",
                                           preferredStyle: .alert)
        
        choiceAlert.addAction(UIAlertAction(title: "📷 With Photo", style: .default) { _ in
            self.presentImagePickerForNewDish()
        })
        
        choiceAlert.addAction(UIAlertAction(title: "Without Photo", style: .default) { _ in
            self.showAddDishForm()
        })
        
        choiceAlert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(choiceAlert, animated: true)
    }
    
    func showAddDishForm() {
        let alert = UIAlertController(title: "Add Dish", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Dish Name" }
        alert.addTextField { $0.placeholder = "Type (entry/main/drink)" }
        alert.addTextField { $0.placeholder = "Ingredients" }
        alert.addTextField { $0.placeholder = "Price"; $0.keyboardType = .decimalPad }
        
        let saveAction = UIAlertAction(title: "Save", style: .default) { _ in
            guard let name = alert.textFields?[0].text, !name.isEmpty,
                  let type = alert.textFields?[1].text, !type.isEmpty,
                  let ingredients = alert.textFields?[2].text,
                  let priceText = alert.textFields?[3].text, let price = Double(priceText)
            else {
                self.showError("Please fill required fields (name, type, price).")
                return
            }
            
            let newDish = Dish(context: self.context)
            newDish.id = UUID()
            newDish.name = name
            newDish.type = type.lowercased()
            newDish.ingredients = ingredients.isEmpty ? nil : ingredients
            newDish.price = price
            newDish.image = self.pendingImageData
            
            do {
                try self.context.save()
                self.pendingImageData = nil
                self.fetchDishes()
                
                // Show success message
                let successAlert = UIAlertController(title: "Success",
                                                    message: "Dish added successfully!",
                                                    preferredStyle: .alert)
                successAlert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(successAlert, animated: true)
            } catch {
                self.showError("Failed to save dish: \(error)")
            }
        }
        
        alert.addAction(saveAction)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            self.pendingImageData = nil
        })
        present(alert, animated: true)
    }
    
    // MARK: - Image Picker for New Dish
    func presentImagePickerForNewDish() {
        let alert = UIAlertController(title: "Select Image Source",
                                      message: nil,
                                      preferredStyle: .actionSheet)
        
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            alert.addAction(UIAlertAction(title: "Camera", style: .default) { _ in
                self.showImagePicker(sourceType: .camera)
            })
        }
        
        alert.addAction(UIAlertAction(title: "Photo Library", style: .default) { _ in
            self.showImagePicker(sourceType: .photoLibrary)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    func showImagePicker(sourceType: UIImagePickerController.SourceType) {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = sourceType
        picker.allowsEditing = true
        present(picker, animated: true)
    }
    
    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        if let image = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage,
           let imageData = image.jpegData(compressionQuality: 0.8) {
            
            // Check if we're editing an existing dish
            if let editingDish = objc_getAssociatedObject(picker, "editingDish") as? Dish {
                // Editing existing dish
                editingDish.image = imageData
                do {
                    try context.save()
                    fetchDishes()
                    let successAlert = UIAlertController(title: "Success",
                                                        message: "Image updated successfully",
                                                        preferredStyle: .alert)
                    successAlert.addAction(UIAlertAction(title: "OK", style: .default))
                    present(successAlert, animated: true)
                } catch {
                    showError("Failed to update image: \(error)")
                }
            } else {
                // Adding new dish - store temporarily and show form
                pendingImageData = imageData
                
                let confirmAlert = UIAlertController(title: "Photo Selected ✓",
                                                     message: "Now enter the dish details",
                                                     preferredStyle: .alert)
                confirmAlert.addAction(UIAlertAction(title: "Continue", style: .default) { _ in
                    self.showAddDishForm()
                })
                confirmAlert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
                    self.pendingImageData = nil
                })
                present(confirmAlert, animated: true)
            }
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
    
    // MARK: - Fetch Dishes
    func fetchDishes() {
        let request: NSFetchRequest<Dish> = Dish.fetchRequest()
        do {
            dishes = try context.fetch(request)
            groupedDishes = Dictionary(grouping: dishes, by: { $0.type ?? "other" })
            
            // Sort sections: entry, main, drink, other
            let preferredOrder = ["entry", "main", "drink"]
            sectionTitles = groupedDishes.keys.sorted { type1, type2 in
                let index1 = preferredOrder.firstIndex(of: type1) ?? Int.max
                let index2 = preferredOrder.firstIndex(of: type2) ?? Int.max
                if index1 != index2 {
                    return index1 < index2
                }
                return type1 < type2
            }
            
            tableView.reloadData()
        } catch {
            showError("Failed to fetch dishes: \(error)")
        }
    }
    
    // MARK: - Multi-Delete Mode
    @objc func toggleMultiDelete() {
        isMultiDeleteMode.toggle()
        
        if isMultiDeleteMode {
            navigationItem.rightBarButtonItems?[1].title = "Done"
            let deleteButton = UIBarButtonItem(title: "Delete Selected",
                                               style: .plain,
                                               target: self,
                                               action: #selector(deleteSelectedDishes))
            deleteButton.tintColor = .systemRed
            navigationItem.leftBarButtonItem = deleteButton
        } else {
            navigationItem.rightBarButtonItems?[1].title = "Delete"
            navigationItem.leftBarButtonItem = nil
            selectedDishes.removeAll()
        }
        
        tableView.reloadData()
    }
    
    @objc func deleteSelectedDishes() {
        if selectedDishes.isEmpty {
            showError("Please select dishes to delete")
            return
        }
        
        let alert = UIAlertController(title: "Delete Dishes",
                                      message: "Are you sure you want to delete \(selectedDishes.count) dish(es)?",
                                      preferredStyle: .alert)
        
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
            for indexPath in self.selectedDishes.sorted(by: { $0.section > $1.section || ($0.section == $1.section && $0.row > $1.row) }) {
                let type = self.sectionTitles[indexPath.section]
                if let dish = self.groupedDishes[type]?[indexPath.row] {
                    self.context.delete(dish)
                }
            }
            
            do {
                try self.context.save()
                self.selectedDishes.removeAll()
                self.isMultiDeleteMode = false
                self.navigationItem.rightBarButtonItems?[1].title = "Delete"
                self.navigationItem.leftBarButtonItem = nil
                self.fetchDishes()
            } catch {
                self.showError("Failed to delete dishes: \(error)")
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    // MARK: - TableView Data Source
    override func numberOfSections(in tableView: UITableView) -> Int {
        return sectionTitles.count
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let type = sectionTitles[section]
        return groupedDishes[type]?.count ?? 0
    }
    
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sectionTitles[section].capitalized
    }
    
    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "DishCell", for: indexPath)
        let type = sectionTitles[indexPath.section]
        
        if let dish = groupedDishes[type]?[indexPath.row] {
            var content = cell.defaultContentConfiguration()
            content.text = dish.name ?? "Unnamed"
            content.secondaryText = "\(dish.type?.capitalized ?? "Unknown") | $\(String(format: "%.2f", dish.price))"
            
            if let imageData = dish.image, let image = UIImage(data: imageData) {
                content.image = image
                content.imageProperties.maximumSize = CGSize(width: 50, height: 50)
                content.imageProperties.cornerRadius = 8
            }
            
            cell.contentConfiguration = content
            
            // Multi-delete mode
            if isMultiDeleteMode {
                if selectedDishes.contains(indexPath) {
                    cell.accessoryType = .checkmark
                    cell.backgroundColor = UIColor.systemRed.withAlphaComponent(0.1)
                } else {
                    cell.accessoryType = .none
                    cell.backgroundColor = .clear
                }
            } else {
                cell.accessoryType = .disclosureIndicator
                cell.backgroundColor = .clear
            }
        }
        
        return cell
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        if isMultiDeleteMode {
            if selectedDishes.contains(indexPath) {
                selectedDishes.remove(indexPath)
            } else {
                selectedDishes.insert(indexPath)
            }
            tableView.reloadRows(at: [indexPath], with: .automatic)
        } else {
            // Navigate to edit dish
            let type = sectionTitles[indexPath.section]
            if let dish = groupedDishes[type]?[indexPath.row] {
                editDish(dish)
            }
        }
    }
    
    // MARK: - Edit Dish
    func editDish(_ dish: Dish) {
        let alert = UIAlertController(title: "Edit Dish", message: nil, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.placeholder = "Dish Name"
            textField.text = dish.name
        }
        alert.addTextField { textField in
            textField.placeholder = "Type (entry/main/drink)"
            textField.text = dish.type
        }
        alert.addTextField { textField in
            textField.placeholder = "Ingredients"
            textField.text = dish.ingredients
        }
        alert.addTextField { textField in
            textField.placeholder = "Price"
            textField.keyboardType = .decimalPad
            textField.text = String(format: "%.2f", dish.price)
        }
        
        let imageAction = UIAlertAction(title: "📷 Change Image", style: .default) { _ in
            self.presentImagePickerForEditDish(dish: dish)
        }
        
        let saveAction = UIAlertAction(title: "Save", style: .default) { _ in
            guard let name = alert.textFields?[0].text, !name.isEmpty,
                  let type = alert.textFields?[1].text, !type.isEmpty,
                  let ingredients = alert.textFields?[2].text,
                  let priceText = alert.textFields?[3].text, let price = Double(priceText)
            else {
                self.showError("Please fill required fields (name, type, price).")
                return
            }
            
            dish.name = name
            dish.type = type.lowercased()
            dish.ingredients = ingredients.isEmpty ? nil : ingredients
            dish.price = price
            
            do {
                try self.context.save()
                self.fetchDishes()
            } catch {
                self.showError("Failed to update dish: \(error)")
            }
        }
        
        let deleteAction = UIAlertAction(title: "Delete", style: .destructive) { _ in
            self.deleteDish(dish)
        }
        
        alert.addAction(imageAction)
        alert.addAction(saveAction)
        alert.addAction(deleteAction)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    func presentImagePickerForEditDish(dish: Dish) {
        let alert = UIAlertController(title: "Select Image Source",
                                      message: nil,
                                      preferredStyle: .actionSheet)
        
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            alert.addAction(UIAlertAction(title: "Camera", style: .default) { _ in
                self.showImagePickerForEdit(sourceType: .camera, dish: dish)
            })
        }
        
        alert.addAction(UIAlertAction(title: "Photo Library", style: .default) { _ in
            self.showImagePickerForEdit(sourceType: .photoLibrary, dish: dish)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    func showImagePickerForEdit(sourceType: UIImagePickerController.SourceType, dish: Dish) {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = sourceType
        picker.allowsEditing = true
        
        // Store dish reference temporarily
        objc_setAssociatedObject(picker, "editingDish", dish, .OBJC_ASSOCIATION_RETAIN)
        
        present(picker, animated: true)
    }
    
    func deleteDish(_ dish: Dish) {
        let alert = UIAlertController(title: "Delete Dish",
                                      message: "Are you sure you want to delete '\(dish.name ?? "this dish")'?",
                                      preferredStyle: .alert)
        
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
            self.context.delete(dish)
            do {
                try self.context.save()
                self.fetchDishes()
            } catch {
                self.showError("Failed to delete dish: \(error)")
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    // MARK: - Helpers
    func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}





