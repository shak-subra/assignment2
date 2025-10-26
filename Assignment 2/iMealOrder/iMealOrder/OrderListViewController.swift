import UIKit
import CoreData

class OrderListViewController: UITableViewController {
    
    var context: NSManagedObjectContext?
    var orders: [Order] = []
    var timer: Timer?
    var selectedOrders: Set<IndexPath> = []
    var isMultiDeleteMode = false
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else { return }
        context = appDelegate.persistentContainer.viewContext
        
        setupUI()
        fetchOrders()
        
        // Debug: Print to verify this is being called
        print("OrderListViewController loaded")
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchOrders()
        
        // Timer to update processing time every second
        timer = Timer.scheduledTimer(timeInterval: 1.0,
                                     target: self,
                                     selector: #selector(updateWaitingTimes),
                                     userInfo: nil,
                                     repeats: true)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }
    
    func setupUI() {
        title = "Order Management"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "OrderCell")
        
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(createOrderTapped)),
            UIBarButtonItem(title: "Delete", style: .plain, target: self, action: #selector(toggleMultiDelete))
        ]
    }
    
    @objc func createOrderTapped() {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let createVC = storyboard.instantiateViewController(withIdentifier: "CreateOrderVC") as? CreateOrderViewController {
            navigationController?.pushViewController(createVC, animated: true)
        }
    }
    
    @objc func toggleMultiDelete() {
        isMultiDeleteMode.toggle()
        
        if isMultiDeleteMode {
            navigationItem.rightBarButtonItems?[1].title = "Done"
            let deleteButton = UIBarButtonItem(title: "Delete Selected",
                                               style: .plain,
                                               target: self,
                                               action: #selector(deleteSelectedOrders))
            deleteButton.tintColor = .systemRed
            navigationItem.leftBarButtonItem = deleteButton
        } else {
            navigationItem.rightBarButtonItems?[1].title = "Delete"
            navigationItem.leftBarButtonItem = nil
            selectedOrders.removeAll()
        }
        
        tableView.reloadData()
    }
    
    @objc func deleteSelectedOrders() {
        guard let context = context else { return }
        
        if selectedOrders.isEmpty {
            showAlert(title: "No Selection", message: "Please select orders to delete")
            return
        }
        
        let alert = UIAlertController(title: "Delete Orders",
                                      message: "Are you sure you want to delete \(selectedOrders.count) order(s)?",
                                      preferredStyle: .alert)
        
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
            for indexPath in self.selectedOrders.sorted(by: { $0.row > $1.row }) {
                let order = self.orders[indexPath.row]
                context.delete(order)
            }
            
            do {
                try context.save()
                self.selectedOrders.removeAll()
                self.isMultiDeleteMode = false
                self.navigationItem.rightBarButtonItems?[1].title = "Delete"
                self.navigationItem.leftBarButtonItem = nil
                self.fetchOrders()
            } catch {
                self.showAlert(title: "Delete Error", message: "Failed to delete orders: \(error)")
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    func fetchOrders() {
        guard let context = context else { return }
        let request: NSFetchRequest<Order> = Order.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "orderTime", ascending: false)]
        
        do {
            orders = try context.fetch(request)
            tableView.reloadData()
        } catch {
            showAlert(title: "Fetch Error", message: "Failed to fetch orders: \(error)")
        }
    }
    
    @objc func updateWaitingTimes() {
        tableView.reloadData()
    }
    
    // MARK: - TableView DataSource
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return orders.count
    }
    
    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "OrderCell", for: indexPath)
        let order = orders[indexPath.row]
        
        let dishes = (order.dishes?.allObjects as? [Dish]) ?? []
        let dishNames = dishes.compactMap { $0.name }.joined(separator: ", ")
        let waitingTime = getOrderWaitingTime(order: order)
        
        var content = cell.defaultContentConfiguration()
        content.text = "\(order.diningOption ?? "Unknown") - Table \(order.tableNumber)"
        
        // Format order time
        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short
        let orderTimeStr = order.orderTime != nil ? timeFormatter.string(from: order.orderTime!) : "N/A"
        
        content.secondaryText = "\(dishNames)\nOrder Time: \(orderTimeStr) | \(waitingTime)"
        cell.contentConfiguration = content
        
        // Multi-delete mode
        if isMultiDeleteMode {
            if selectedOrders.contains(indexPath) {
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
        
        return cell
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        if isMultiDeleteMode {
            if selectedOrders.contains(indexPath) {
                selectedOrders.remove(indexPath)
            } else {
                selectedOrders.insert(indexPath)
            }
            tableView.reloadRows(at: [indexPath], with: .automatic)
        } else {
            // Navigate to edit order
            let order = orders[indexPath.row]
            let storyboard = UIStoryboard(name: "Main", bundle: nil)
            if let editVC = storyboard.instantiateViewController(withIdentifier: "EditOrderVC") as? EditOrderViewController {
                editVC.editingOrder = order
                navigationController?.pushViewController(editVC, animated: true)
            }
        }
    }
    
    override func tableView(_ tableView: UITableView,
                            commit editingStyle: UITableViewCell.EditingStyle,
                            forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            let orderToDelete = orders[indexPath.row]
            
            let alert = UIAlertController(title: "Delete Order",
                                          message: "Are you sure you want to delete this order?",
                                          preferredStyle: .alert)
            
            alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
                self.context?.delete(orderToDelete)
                do {
                    try self.context?.save()
                    self.fetchOrders()
                } catch {
                    self.showAlert(title: "Delete Error", message: "Failed to delete order: \(error)")
                }
            })
            
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            present(alert, animated: true)
        }
    }
    
    // MARK: - Helpers
    func getOrderWaitingTime(order: Order) -> String {
        guard let orderTime = order.orderTime else { return "No Time" }
        if order.done { return "Status: Done" }
        let interval = Date().timeIntervalSince(orderTime)
        let minutes = Int(interval) / 60
        let seconds = Int(interval) % 60
        return "Processing: \(minutes)m \(seconds)s"
    }
    
    func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title,
                                      message: message,
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}






