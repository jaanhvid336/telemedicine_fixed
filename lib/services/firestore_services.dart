import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Use the signed-in directory, never another person’s private user record.
  Future<List<Map<String, dynamic>>> fetchDoctors() async {
    final profiles = await _firestore.collection('doctor_profile').get();
    return [
      for (final profile in profiles.docs)
        {
          'name': profile.data()['name'] ?? profile.data()['doctorName'],
          'speciality': profile.data()['speciality'],
          'experience': profile.data()['experience'],
          'phoneNo': profile.data()['phone'],
        },
    ];
  }
}
