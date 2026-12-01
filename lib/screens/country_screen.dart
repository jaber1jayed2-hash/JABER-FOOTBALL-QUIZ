
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CountryScreen extends StatefulWidget {
  final VoidCallback onSaved;

  const CountryScreen({
    super.key,
    required this.onSaved,
  });

  @override
  State<CountryScreen> createState() => _CountryScreenState();
}

class _CountryScreenState extends State<CountryScreen> {
  final supabase = Supabase.instance.client;

  String? selectedCountry;
  bool loading = false;

  final List<String> countries = [
    'Bangladesh',
    'Afghanistan',
    'Albania',
    'Algeria',
    'Argentina',
    'Australia',
    'Austria',
    'Bahrain',
    'Belgium',
    'Brazil',
    'Canada',
    'China',
    'Colombia',
    'Croatia',
    'Denmark',
    'Egypt',
    'England',
    'Finland',
    'France',
    'Germany',
    'Ghana',
    'India',
    'Indonesia',
    'Iran',
    'Iraq',
    'Italy',
    'Japan',
    'Malaysia',
    'Mexico',
    'Morocco',
    'Nepal',
    'Netherlands',
    'Nigeria',
    'Norway',
    'Pakistan',
    'Palestine',
    'Portugal',
    'Qatar',
    'Russia',
    'Saudi Arabia',
    'Scotland',
    'Senegal',
    'South Africa',
    'South Korea',
    'Spain',
    'Sri Lanka',
    'Sweden',
    'Switzerland',
    'Turkey',
    'United Arab Emirates',
    'United States',
    'Uruguay',
    'Wales',
  ];

  Future<void> saveCountry() async {
    if (selectedCountry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('প্রথমে আপনার দেশ নির্বাচন করুন'),
        ),
      );
      return;
    }

    final user = supabase.auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('আপনি লগইন করেননি'),
        ),
      );
      return;
    }

    setState(() {
      loading = true;
    });

    try {
      await supabase
          .from('profiles')
          .update({
            'country': selectedCountry,
          })
          .eq('id', user.id);

      if (!mounted) return;

      widget.onSaved();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('দেশ সেভ করা যায়নি: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF27D66B);
    const background = Color(0xFF090D0B);
    const surface = Color(0xFF151D18);

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.public,
                  size: 90,
                  color: green,
                ),

                const SizedBox(height: 25),

                const Text(
                  'আপনার দেশ নির্বাচন করুন',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'আপনার দেশের নাম নির্বাচন করুন। '
                  'এটি আপনার প্রোফাইল ও লিডারবোর্ডে '
                  'দেখানো হবে।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    height: 1.6,
                  ),
                ),

                const SizedBox(height: 35),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: green.withOpacity(0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'COUNTRY',
                        style: TextStyle(
                          color: green,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                      ),

                      const SizedBox(height: 15),

                      DropdownButtonFormField<String>(
                        value: selectedCountry,
                        isExpanded: true,
                        dropdownColor: surface,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                        decoration: InputDecoration(
                          hintText: 'দেশ নির্বাচন করুন',
                          hintStyle: const TextStyle(
                            color: Colors.white54,
                          ),
                          filled: true,
                          fillColor: background,
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Colors.white12,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: green,
                            ),
                          ),
                        ),
                        items: countries.map((country) {
                          return DropdownMenuItem<String>(
                            value: country,
                            child: Text(country),
                          );
                        }).toList(),
                        onChanged: loading
                            ? null
                            : (value) {
                                setState(() {
                                  selectedCountry = value;
                                });
                              },
                      ),

                      const SizedBox(height: 25),

                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: FilledButton(
                          onPressed: loading
                              ? null
                              : saveCountry,
                          style: FilledButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(14),
                            ),
                          ),
                          child: loading
                              ? const CircularProgressIndicator(
                                  color: Colors.black,
                                )
                              : const Text(
                                  'Continue',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
