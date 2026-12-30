// forgot_password_screen.dart
//in this screen user enters the email then it is check in the fb whether thAt email is valid or not.. if valid mail is sent to that respective email address for password reset.
//that mail contains the link for password reset.
//if email address entered is not  valid it shows the error k enter the valid email address

//libraries import
import 'package:flutter/material.dart'; //Flutter UI components (buttons, text, layout, etc.)
import 'package:firebase_auth/firebase_auth.dart'; //Used for authentication (sending reset email)
import 'package:cloud_firestore/cloud_firestore.dart'; //Used to access Firestore

//forgot password StatefulWidget class or parent class
//it is used reuse  to Flutter’s built-in functionality such as UI rendering(show ui on the screen), lifecycle methods, and state management.
//UI can change dynamically for stateful widget
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({Key? key})
      : super(key: key); //creating objects of this screen / constructor
//Connects this widget with its state class

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState(); //for StatelessWidget
}

//This class controls: logic, UI updates, user interaction
//stateless
class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>(); //for validation of form
  final TextEditingController _emailController =
      TextEditingController(); //user input of email field
  bool _isLoading = false; //Controls loading spinner
  bool _emailSent = false; //Tracks if email is successfully sent
  String? _errorMessage; //stores error message

  @override //method of replacing parent class with my own  version
  //called when screen is destroyed and also frees the memory
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  //checks the db if email is valid or not
  Future<void> _resetPassword() async {
    //async : function runs in bg without freezing the app ....this function is created because firebase takes time
    if (!_formKey.currentState!.validate()) return; //checking if email is valid

    setState(() {
      _isLoading = true; //loading
      _errorMessage = null; //clears the error message if any
      //initially there will be no error
    });

    try {
      //checking email is in db or not
      final email = _emailController.text.trim(); //input from the field
//trim is removing the spaces from start or end if they are entered by user
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users') //collection name: users
          .where('email', isEqualTo: email) //entered email=stored mail in db
          .get();

      ///if email not found
      if (querySnapshot.docs.isEmpty) {
        setState(() {
          _errorMessage = 'No account found with this email.'; //error message
          _isLoading = false; //stop loading
        });
        return; //exit
      }

      await FirebaseAuth.instance.sendPasswordResetEmail(
          email: email); //send email for password reset link

      if (mounted) {
        //if the user still on the screen or not other wise it will crash
        setState(() {
          _emailSent = true; //mail sent
          _isLoading = false; //loading stops
        });
      } //error handling
    } catch (e) {
      //if any error occurs
      setState(() {
        _errorMessage = "Error: ${e.toString()}"; //show error message
        _isLoading = false; //stop loading
      });
    }
  }

  //ui of the page
  @override
  Widget build(BuildContext context) {
    //builds ui on the screen
    return Scaffold(
      //basic screen layout
      appBar: AppBar(
        title: const Text('Reset Password'), //page title
        centerTitle: true,
        backgroundColor: Colors.deepPurple,
      ),
      body: Center(
        //Center(horizontally)
        child: SingleChildScrollView(
          //for scrolling
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center, //center (vertically)
            //if mail sent show success message otherwise show form
            children: [
              _emailSent ? _buildSuccessUI() : _buildFormUI()
            ], //_buildFormUI():  Function that builds form
          ),
        ),
      ),
    );
  }

  //form build function
  Widget _buildFormUI() {
    //builds form
    return Form(
      //form fields
      key: _formKey, //identify and control the form specially for validation
      child: Column(
        children: [
          //button
          const Icon(Icons.lock_reset,
              size: 100, color: Colors.deepPurple), //icon
          const SizedBox(height: 20), //button size
          const Text(
            //PASSWORD forgot text
            "Forgot Password?", //button text
            //text style
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ), //TExT STYLING
          ),
          const SizedBox(height: 10),
          //field items or styling
          const Text(
            "Enter your email to receive a reset link", //TEXT BOX K upr show ho ga
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 30),
          TextFormField(
            //input
            controller: _emailController,
            decoration: InputDecoration(
              hintText: 'Email Address', //INSIDE TEXT BOX
              prefixIcon: const Icon(Icons.email),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12), //outline of  the field
              ),
            ), //email checks
            validator: (value) =>
                (value == null || !value.contains('@')) //EMAIL SHOULD
                    ? 'Enter a valid email' //if one of both is true give error
                    : null, //IF BOTH THEN  O ERROR
          ),
          //how error will be shown
          if (_errorMessage != null) ...[
            //email should not be null
            const SizedBox(height: 10), //box size
            Text(_errorMessage!,
                style: const TextStyle(color: Colors.red)), //styling
          ],
          const SizedBox(height: 30), //boxS size
          SizedBox(
            width: double.infinity,
            height: 50,
            //button
            child: ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : _resetPassword, //if pressed button pe loading show if not to show RESET PASSWORD
              //STYLING
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              //LOADINg
              child: _isLoading
                  ? const CircularProgressIndicator(
                      color: Colors
                          .white) //IF PRESSED AND LOADING HO RHI HAI: CIRCULAR LOADING WHITE COLOR MEIn
                  : const Text(
                      //IF NO  LOADING
                      "Send Reset Link",
                      style: TextStyle(color: Colors.white), //TEXT STYLING
                    ),
            ),
          ),
        ],
      ),
    );
  }

  //KOI ERROR NHI AYA EMAIL SuCCESSFULLY SENT HO GAI
  Widget _buildSuccessUI() {
    return Column(
      children: [
        const Icon(Icons.check_circle, size: 100, color: Colors.green),
        const SizedBox(height: 20),
        //TEXT MESSAGE
        const Text(
          "Email Sent!",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        //MESSAGE AFTER EMAIL IS SENT
        const SizedBox(height: 10),
        Text("Reset link sent to ${_emailController.text}"),
        const SizedBox(height: 30),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Back to Login"),
        ),
      ],
    );
  }
}
