//
//  EditOrderViewController.swift
//  iMealOrder
//
//  Created by user280189 on 10/26/25.
//


import UIKit
import CoreData

class EditOrderViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    
    @IBOutlet weak var diningOptionSegmentedControl: UISegmentedControl!
    @IBOutlet weak var tableNumberTextField: UITextField!
    @IBOutlet weak var dishesTableView: UITableView!
    @IBOutlet weak var totalPriceLabel: UILabel!
    @IBOutlet weak var doneSwitch: UISwitch!
    @IBOutlet weak var processingTimeLabel: UILabel!
    
    var editingOrder: Order?
    var context: NSManagedObjectContext?
    var dishes: [Dish] = []
    var groupedDishes: [String: [Dish]] = [:]
    var sectionTitles: [String] = []
    var selectedDishes: Set<UUID> = []
    var timer: Timer?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        context = appDelegate.persistentContainer.viewContext
        
        setupUI()
        fetchDishes()
        if let order = editingOrder {
            displayOrder(order)
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startProcessingTimeTimer()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }
    
    func setupUI() {
        title = "Edit Order"
        view.backgroundColor = .systemBackground
        
        tableNumberTextField.keyboardType = .numberPad
        dishesTableView.delegate = self
        dishesTableView.dataSource = self
        dishesTableView.register(UITableViewCell.self, forCellReuseIdentifier: "DishCell")
        dishesTableView.allowsMultipleSelection = true
        
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(title: "Save", style: .done, target: self, action: #selector(saveOrder)),
            UIBarButtonItem(title: "Delete", style: .plain, target: self, action: #selector(deleteOrder))
        ]
        navigationItem.rightBarButtonItems?[1].tintColor = .systemRed
    }
    
    func fetchDishes() {
        guard let context = context else { return }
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
            
            dishesTableView.reloadData()
        } catch {
            showAlert(title: "Error", message: "Failed to fetch dishes: \(error)")
        }
    }
    
    func displayOrder(_ order: Order) {
        // Dining Option
        if order.diningOption == "Dine In" {
            diningOptionSegmentedControl.selectedSegmentIndex = 0
        } else {
            diningOptionSegmentedControl.selectedSegmentIndex = 1
        }
        
        // Table Number
        if order.tableNumber > 0 {
            tableNumberTextField.text = String(order.tableNumber)
        }
        
        // Done Status
        doneSwitch.isOn = order.done
        
        // Selected Dishes - mark existing dishes as selected
        if let orderDishes = order.dishes as? Set<Dish> {
            selectedDishes = Set(orderDishes.compactMap { $0.id })
        }
        
        updateTotalPrice()
        updateProcessingTime()
    }
    
    func startProcessingTimeTimer() {
        timer = Timer.scheduledTimer(timeInterval: 1.0,
                                     target: self,
                                     selector: #selector(updateProcessingTime),
                                     userInfo: nil,
                                     repeats: true)
    }
    
    @objc func updateProcessingTime() {
        guard let order = editingOrder, let orderTime = order.orderTime else {
            processingTimeLabel?.text = "Processing Time: N/A"
            return
        }
        
        if order.done {
            processingTimeLabel?.text = "Status: Done ✓"
            processingTimeLabel?.textColor = .systemGreen
        } else {
            let interval = Date().timeIntervalSince(orderTime)
            let minutes = Int(interval) / 60
            let seconds = Int(interval) % 60
            processingTimeLabel?.text = "Processing Time: \(minutes)m \(seconds)s"
            processingTimeLabel?.textColor = .systemOrange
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
                content.imageProperties.cornerRadius = 5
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
        tableView.deselectRow(at: indexPath, animated: true)
        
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
        guard let context = context, let order = editingOrder else { return }
        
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
        
        // Update order
        order.diningOption = diningOption
        
        if diningOption == "Dine In", let tableNumText = tableNumberTextField.text, let tableNum = Int16(tableNumText) {
            order.tableNumber = tableNum
        } else {
            order.tableNumber = 0
        }
        
        // Update dishes
        var total = 0.0
        var orderDishes = Set<Dish>()
        for dishId in selectedDishes {
            if let dish = dishes.first(where: { $0.id == dishId }) {
                orderDishes.insert(dish)
                total += dish.price
            }
        }
        order.dishes = NSSet(set: orderDishes)
        order.totalPrice = total
        order.done = doneSwitch.isOn
        
        // Keep original order time
        if order.orderTime == nil {
            order.orderTime = Date()
        }
        
        do {
            try context.save()
            
            // Show success feedback
            let alert = UIAlertController(title: "Success", message: "Order updated successfully", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                self.navigationController?.popViewController(animated: true)
            })
            present(alert, animated: true)
        } catch {
            showAlert(title: "Save Error", message: "Failed to save order: \(error)")
        }
    }
    
    @objc func deleteOrder() {
        let alert = UIAlertController(title: "Delete Order",
                                      message: "Are you sure you want to delete this order?",
                                      preferredStyle: .alert)
        
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
            guard let context = self.context, let order = self.editingOrder else { return }
            context.delete(order)
            do {
                try context.save()
                self.navigationController?.popViewController(animated: true)
            } catch {
                self.showAlert(title: "Delete Error", message: "Failed to delete order: \(error)")
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}