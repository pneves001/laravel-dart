/// Laravel Socialite ported to Dart (OAuth2 Social Authentication for GitHub, Google, Facebook, Twitter, LinkedIn, GitLab, Bitbucket).
library;

import 'dart:async';
import 'dart:convert';

import '../illuminate/http/http.dart';
import '../illuminate/session/session.dart';
import '../illuminate/support/support.dart';

part 'socialite_user.dart';
part 'abstract_provider.dart';
part 'providers/github_provider.dart';
part 'providers/google_provider.dart';
part 'providers/facebook_provider.dart';
part 'providers/twitter_provider.dart';
part 'providers/linkedin_provider.dart';
part 'providers/gitlab_provider.dart';
part 'providers/bitbucket_provider.dart';
part 'socialite_manager.dart';
