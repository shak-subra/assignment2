import UIKit

class LoginViewController: UIViewController {
    
    @IBOutlet weak var usernameTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var loginButton: UIButton!
    @IBOutlet weak var errorLabel: UILabel!
    
    // Hardcoded accounts
    let adminUsername = "admin"
    let adminPassword = "admin123"
    
    let employeeUsername = "employee"
    let employeePassword = "employee123"
    
    override func viewDidLoad() {
        super.viewDidLoad()
        errorLabel.text = ""
        setupUI()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Clear fields when returning to login
        usernameTextField.text = ""
        passwordTextField.text = ""
        errorLabel.text = ""
        
        // Hide navigation bar on login screen
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Show navigation bar when leaving login
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }
    
    func setupUI() {
        // Style login button
        loginButton.layer.cornerRadius = 8
        loginButton.backgroundColor = UIColor.systemGray6
        loginButton.setTitleColor(.white, for: .normal)
        loginButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        
        // Style text fields
        [usernameTextField, passwordTextField].forEach { textField in
            textField?.layer.borderColor = UIColor.systemGray4.cgColor
            textField?.layer.borderWidth = 1
            textField?.layer.cornerRadius = 8
            textField?.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 0))
            textField?.leftViewMode = .always
        }
        
        // Password security
        passwordTextField.isSecureTextEntry = true
        
        // Set delegates for return key handling
        usernameTextField.delegate = self
        passwordTextField.delegate = self
        
        // Dismiss keyboard on tap
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        view.addGestureRecognizer(tapGesture)
    }
    
    @objc func dismissKeyboard() {
        view.endEditing(true)
    }
    
    @IBAction func loginTapped(_ sender: UIButton) {
        guard let username = usernameTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !username.isEmpty,
              let password = passwordTextField.text, !password.isEmpty else {
            showError("Please enter username and password")
            return
        }
        
        // Add button feedback
        sender.alpha = 0.5
        UIView.animate(withDuration: 0.2) {
            sender.alpha = 1.0
        }
        
        authenticateUser(username: username, password: password)
    }
    
    func authenticateUser(username: String, password: String) {
        if username == adminUsername && password == adminPassword {
            navigateToHome(role: "Admin")
        } else if username == employeeUsername && password == employeePassword {
            navigateToHome(role: "Employee")
        } else {
            showError("Invalid username or password")
            
            // Shake animation for error feedback
            shakeView(errorLabel)
        }
    }
    
    func navigateToHome(role: String) {
        // Save user role
        UserDefaults.standard.set(role, forKey: "userRole")
        
        // Navigate to Home
        guard let homeVC = storyboard?.instantiateViewController(withIdentifier: "HomeVC") as? HomeViewController else {
            showError("Navigation error")
            return
        }
        homeVC.userRole = role
        
        // Check if we already have a navigation controller
        if let navigationController = navigationController {
            // We're already in a nav controller, just push
            navigationController.pushViewController(homeVC, animated: true)
        } else {
            // Create a new navigation controller
            let navController = UINavigationController(rootViewController: homeVC)
            navController.modalPresentationStyle = .fullScreen
            
            // Replace the window's root view controller
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                window.rootViewController = navController
                UIView.transition(with: window,
                                duration: 0.3,
                                options: .transitionCrossDissolve,
                                animations: nil,
                                completion: nil)
            }
        }
    }
    
    func showError(_ message: String) {
        errorLabel.text = message
        errorLabel.textColor = .systemRed
        errorLabel.font = UIFont.systemFont(ofSize: 14)
        
        // Auto-clear error after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            UIView.animate(withDuration: 0.3) {
                self.errorLabel.alpha = 0
            } completion: { _ in
                self.errorLabel.text = ""
                self.errorLabel.alpha = 1
            }
        }
    }
    
    func shakeView(_ view: UIView) {
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.duration = 0.6
        animation.values = [-20, 20, -20, 20, -10, 10, -5, 5, 0]
        view.layer.add(animation, forKey: "shake")
    }
}

// MARK: - UITextFieldDelegate
extension LoginViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == usernameTextField {
            passwordTextField.becomeFirstResponder()
        } else if textField == passwordTextField {
            textField.resignFirstResponder()
            loginTapped(loginButton)
        }
        return true
    }
}
