import UIKit

class HomeViewController: UIViewController {
    
    @IBOutlet weak var dishManagementButton: UIButton!
    @IBOutlet weak var orderManagementButton: UIButton!
    @IBOutlet weak var welcomeLabel: UILabel!
    
    var userRole: String?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupNavigationBar()
        setupUI()
        personaliseAccess()
    }
    
    func setupNavigationBar() {
        self.title = "iMealOrder Home"
        navigationController?.navigationBar.prefersLargeTitles = true
        
        // Disable back button (since we're at home after login)
        navigationItem.hidesBackButton = true
        
        let logoutButton = UIBarButtonItem(title: "Logout",
                                           style: .plain,
                                           target: self,
                                           action: #selector(logoutTapped))
        navigationItem.rightBarButtonItem = logoutButton
    }
    
    func setupUI() {
        // Don't set initial text here - it will be set in personaliseAccess()
        welcomeLabel.font = UIFont.boldSystemFont(ofSize: 24)
        welcomeLabel.textAlignment = .center
        
        // Style buttons
        [dishManagementButton, orderManagementButton].forEach { button in
            button?.layer.cornerRadius = 12
            button?.layer.shadowColor = UIColor.black.cgColor
            button?.layer.shadowOffset = CGSize(width: 0, height: 2)
            button?.layer.shadowRadius = 4
            button?.layer.shadowOpacity = 0.2
            button?.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        }
    }
    
    func personaliseAccess() {
        if userRole == nil {
            userRole = UserDefaults.standard.string(forKey: "userRole")
        }
        
        if userRole == "Employee" {
            // Employee: can only manage orders
            dishManagementButton.isHidden = true
            dishManagementButton.isEnabled = false
            welcomeLabel.text = "Hello, Employee!"
        } else {
            // Admin: can access everything
            dishManagementButton.isHidden = false
            dishManagementButton.isEnabled = true
            welcomeLabel.text = "Hello, Admin!"
        }
        
        // Enable multiple lines for the label
        welcomeLabel.numberOfLines = 0
    }
    
    @IBAction func manageDishesTapped(_ sender: UIButton) {
        // Navigate to Dish List
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let dishVC = storyboard.instantiateViewController(withIdentifier: "DishVC") as? DishListViewController {
            navigationController?.pushViewController(dishVC, animated: true)
        }
    }
    
    @IBAction func manageOrdersTapped(_ sender: UIButton) {
        // Navigate to Order List
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let orderVC = storyboard.instantiateViewController(withIdentifier: "OrderListVC") as? OrderListViewController {
            navigationController?.pushViewController(orderVC, animated: true)
        }
    }
    
    // Logout action
    @objc func logoutTapped() {
        let alert = UIAlertController(title: "Logout",
                                      message: "Are you sure you want to logout?",
                                      preferredStyle: .alert)
        
        alert.addAction(UIAlertAction(title: "Logout", style: .destructive) { _ in
            // Clear stored role
            UserDefaults.standard.removeObject(forKey: "userRole")
            
            // Navigate back to Login screen
            // Try multiple methods to ensure it works
            
            // Method 1: Pop to root (if LoginVC is in nav stack)
            if let navigationController = self.navigationController {
                navigationController.popToRootViewController(animated: true)
            }
            
            // Method 2: If that doesn't work, dismiss to root
            if self.navigationController?.viewControllers.first is HomeViewController {
                // We need to get back to LoginVC
                // Find the window and reset root view controller
                if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let window = windowScene.windows.first,
                   let loginVC = self.storyboard?.instantiateViewController(withIdentifier: "LoginVC") {
                    let navController = UINavigationController(rootViewController: loginVC)
                    window.rootViewController = navController
                    window.makeKeyAndVisible()
                }
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}


