//
//  CreateOrderViewController.swift
//  iMealOrder
//
//  Created by user280189 on 10/26/25.
//


import UIKit
import CoreData

class CreateOrderViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    
    @IBOutlet weak var diningOptionSegmentedControl: UISegmentedControl!
    @IBOutlet weak var tableNumberTextField: UITextField!
    @IBOutlet weak var dishesTableView: UITableView!
    @IBOutlet weak var totalPriceLabel: UILabel!
    
    var context: NSManagedObjectContext?
    var dishes: [Dish] = []
    var groupedDishes: [String: [Dish]] = [:]
    var sectionTitles: [String] = []
    var selectedDishes: Set<UUID> = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        context = appDelegate.persistentContainer.viewContext
        
        setupUI()
        fetchDishes()
    }
    
    func setupUI() {
        title = "Create Order"
        tableNumberTextField.keyboardType = .numberPad
        dishesTableView.delegate = self
        dishesTableView.dataSource = self
        dishesTableView.register(UITableViewCell.self, forCellReuseIdentifier: "DishCell")
        dishesTableView.allowsMultipleSelection = true
        
        updateTotalPrice()
        
        // Add Save button
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Save",
                                                            style: .done,
                                                            target: self,
                                                            action: #selector(saveOrder))
    }
    
    func fetchDishes() {
        guard let context = context else { return }
        let request: NSFetchRequest<Dish> = Dish.fetchRequest()
        do {
            dishes = try context.fetch(request)
            groupedDishes = Dictionary(grouping: dishes, by: { $0.type ?? "Other" })
            sectionTitles = groupedDishes.keys.sorted()
            dishesTableView.reloadData()
        } catch {
            showAlert(title: "Error", message: "Failed to fetch dishes: \(error)")
        }
    }
    
    // MARK: - TableView DataSource
    func numberOfSections(in tableView: UITableView) -> Int {
        return sectionTitles.count
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let type = sectionTitles[section]
        return groupedDishes[type]?.count ?? 0
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sectionTitles[section].capitalized
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "DishCell", for: indexPath)
        let type = sectionTitles[indexPath.section]
        
        if let dish = groupedDishes[type]?[indexPath.row] {
            var content = cell.defaultContentConfiguration()
            content.text = dish.name ?? "Unnamed"
            content.secondaryText = "$\(String(format: "%.2f", dish.price))"
            
            if let imageData = dish.image, let image = UIImage(data: imageData) {
                content.image = image
                content.imageProperties.maximumSize = CGSize(width: 40, height: 40)
            }
            
            cell.contentConfiguration = content
            
            // Mark as selected if in selectedDishes
            if let id = dish.id, selectedDishes.contains(id) {
                cell.accessoryType = .checkmark
                cell.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.1)
            } else {
                cell.accessoryType = .none
                cell.backgroundColor = .clear
            }
        }
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let type = sectionTitles[indexPath.section]
        if let dish = groupedDishes[type]?[indexPath.row], let dishId = dish.id {
            if selectedDishes.contains(dishId) {
                selectedDishes.remove(dishId)
            } else {
                selectedDishes.insert(dishId)
            }
            tableView.reloadRows(at: [indexPath], with: .automatic)
            updateTotalPrice()
        }
    }
    
    func updateTotalPrice() {
        var total = 0.0
        for dishId in selectedDishes {
            if let dish = dishes.first(where: { $0.id == dishId }) {
                total += dish.price
            }
        }
        totalPriceLabel.text = String(format: "Total: $%.2f", total)
    }
    
    @objc func saveOrder() {
        guard let context = context else { return }
        
        // Validate
        if selectedDishes.isEmpty {
            showAlert(title: "Validation Error", message: "Please select at least one dish")
            return
        }
        
        let diningOption = diningOptionSegmentedControl.selectedSegmentIndex == 0 ? "Dine In" : "Take Away"
        
        if diningOption == "Dine In" {
            if let tableText = tableNumberTextField.text, tableText.isEmpty {
                showAlert(title: "Validation Error", message: "Please enter table number for Dine In")
                return
            }
        }
        
        // Create order
        let newOrder = Order(context: context)
        newOrder.orderNumber = UUID()
        newOrder.diningOption = diningOption
        newOrder.orderTime = Date()
        newOrder.done = false
        
        if diningOption == "Dine In", let tableNumText = tableNumberTextField.text, let tableNum = Int16(tableNumText) {
            newOrder.tableNumber = tableNum
        } else {
            newOrder.tableNumber = 0
        }
        
        // Add selected dishes
        var total = 0.0
        var orderDishes = Set<Dish>()
        for dishId in selectedDishes {
            if let dish = dishes.first(where: { $0.id == dishId }) {
                orderDishes.insert(dish)
                total += dish.price
            }
        }
        newOrder.dishes = NSSet(set: orderDishes)
        newOrder.totalPrice = total
        
        do {
            try context.save()
            navigationController?.popViewController(animated: true)
        } catch {
            showAlert(title: "Save Error", message: "Failed to save order: \(error)")
        }
    }
    
    func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}