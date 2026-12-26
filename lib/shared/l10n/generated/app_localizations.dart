import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh')
  ];

  /// No description provided for @navWiki.
  ///
  /// In en, this message translates to:
  /// **'Wiki'**
  String get navWiki;

  /// No description provided for @navAI.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get navAI;

  /// No description provided for @navMaterials.
  ///
  /// In en, this message translates to:
  /// **'Materials'**
  String get navMaterials;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsThemeArk.
  ///
  /// In en, this message translates to:
  /// **'Night mode'**
  String get settingsThemeArk;

  /// No description provided for @settingsThemeEndfield.
  ///
  /// In en, this message translates to:
  /// **'Day mode'**
  String get settingsThemeEndfield;

  /// No description provided for @settingsThemeArkShort.
  ///
  /// In en, this message translates to:
  /// **'NIGHT'**
  String get settingsThemeArkShort;

  /// No description provided for @settingsThemeEndfieldShort.
  ///
  /// In en, this message translates to:
  /// **'DAY'**
  String get settingsThemeEndfieldShort;

  /// No description provided for @localeEnglishShort.
  ///
  /// In en, this message translates to:
  /// **'EN'**
  String get localeEnglishShort;

  /// No description provided for @localeChineseShort.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get localeChineseShort;

  /// No description provided for @settingsProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsProfile;

  /// No description provided for @settingsProfileSectionCode.
  ///
  /// In en, this message translates to:
  /// **'PROFILE'**
  String get settingsProfileSectionCode;

  /// No description provided for @profileNicknameLabel.
  ///
  /// In en, this message translates to:
  /// **'Form of address'**
  String get profileNicknameLabel;

  /// No description provided for @profileNicknameHelp.
  ///
  /// In en, this message translates to:
  /// **'Sets the Doctor\'s name shown in the story text, as in Dr. xxx. Left empty, it is the default: Doctor.'**
  String get profileNicknameHelp;

  /// No description provided for @profileNicknameDefault.
  ///
  /// In en, this message translates to:
  /// **'Doctor'**
  String get profileNicknameDefault;

  /// No description provided for @settingsAiServices.
  ///
  /// In en, this message translates to:
  /// **'AI Services'**
  String get settingsAiServices;

  /// No description provided for @settingsAiSectionCode.
  ///
  /// In en, this message translates to:
  /// **'AI SERVICE'**
  String get settingsAiSectionCode;

  /// No description provided for @settingsApiSettings.
  ///
  /// In en, this message translates to:
  /// **'API Settings'**
  String get settingsApiSettings;

  /// No description provided for @settingsApiSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Configure the chat provider'**
  String get settingsApiSettingsDesc;

  /// No description provided for @settingsProfileSectionsOpen.
  ///
  /// In en, this message translates to:
  /// **'Open file sections by default'**
  String get settingsProfileSectionsOpen;

  /// No description provided for @settingsProfileSectionsOpenDesc.
  ///
  /// In en, this message translates to:
  /// **'Whether the sections of a file, such as an operator\'s, start folded or open when its page opens.'**
  String get settingsProfileSectionsOpenDesc;

  /// No description provided for @settingsSkipUnreadOpens.
  ///
  /// In en, this message translates to:
  /// **'Don\'t record stories that were only tapped'**
  String get settingsSkipUnreadOpens;

  /// No description provided for @settingsSkipUnreadOpensDesc.
  ///
  /// In en, this message translates to:
  /// **'A story opened and left without reading on from the line it opened at is not added to Recently read.'**
  String get settingsSkipUnreadOpensDesc;

  /// No description provided for @settingsSessionLogs.
  ///
  /// In en, this message translates to:
  /// **'Save AI conversations'**
  String get settingsSessionLogs;

  /// No description provided for @settingsSessionLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Fully record every AI conversation to the chat_sessions folder in device storage, used by Chat History for viewing and restoring. When off, AI conversations are not recorded.'**
  String get settingsSessionLogsDesc;

  /// No description provided for @settingsKnowledgeBase.
  ///
  /// In en, this message translates to:
  /// **'Knowledge Base Management'**
  String get settingsKnowledgeBase;

  /// No description provided for @settingsKnowledgeSectionCode.
  ///
  /// In en, this message translates to:
  /// **'KNOWLEDGE BASE'**
  String get settingsKnowledgeSectionCode;

  /// No description provided for @settingsKnowledgeBaseDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage GameData knowledge base'**
  String get settingsKnowledgeBaseDesc;

  /// No description provided for @apiSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'API Settings'**
  String get apiSettingsTitle;

  /// No description provided for @apiSettingsChatSection.
  ///
  /// In en, this message translates to:
  /// **'Chat API'**
  String get apiSettingsChatSection;

  /// No description provided for @apiSettingsChatDesc.
  ///
  /// In en, this message translates to:
  /// **'Used for Ask AI (story questions).'**
  String get apiSettingsChatDesc;

  /// No description provided for @apiSettingsEmbeddingSection.
  ///
  /// In en, this message translates to:
  /// **'Embedding API (optional)'**
  String get apiSettingsEmbeddingSection;

  /// No description provided for @apiSettingsEmbeddingDesc.
  ///
  /// In en, this message translates to:
  /// **'Enables semantic story-line recall for investigations. The model\'s vectors must match those of the installed knowledge base (qwen3.7-text-embedding). Without a key only keyword search is used, and answers will be much worse.'**
  String get apiSettingsEmbeddingDesc;

  /// No description provided for @apiSettingsLabelBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get apiSettingsLabelBaseUrl;

  /// No description provided for @apiSettingsLabelApiKey.
  ///
  /// In en, this message translates to:
  /// **'API KEY'**
  String get apiSettingsLabelApiKey;

  /// No description provided for @apiSettingsLabelModel.
  ///
  /// In en, this message translates to:
  /// **'MODEL'**
  String get apiSettingsLabelModel;

  /// No description provided for @apiSettingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save Configuration'**
  String get apiSettingsSave;

  /// No description provided for @apiSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get apiSettingsSaved;

  /// No description provided for @kbTitle.
  ///
  /// In en, this message translates to:
  /// **'Knowledge Base'**
  String get kbTitle;

  /// No description provided for @kbUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get kbUpdate;

  /// No description provided for @kbUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get kbUpToDate;

  /// No description provided for @kbRedownload.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get kbRedownload;

  /// No description provided for @kbRedownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Download the knowledge base again?'**
  String get kbRedownloadTitle;

  /// No description provided for @kbRedownloadBody.
  ///
  /// In en, this message translates to:
  /// **'You already have the latest version. Downloading again rebuilds the database (about 1 GB of free space needed). Unless something is wrong, it is rarely necessary.'**
  String get kbRedownloadBody;

  /// No description provided for @kbRedownloadConfirm.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get kbRedownloadConfirm;

  /// No description provided for @kbCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get kbCancel;

  /// No description provided for @materialsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get materialsCancel;

  /// No description provided for @bookmarksTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarksTitle;

  /// No description provided for @bookmarksLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load bookmarks: {error}'**
  String bookmarksLoadFailed(Object error);

  /// No description provided for @bookmarksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get bookmarksEmpty;

  /// No description provided for @bookmarksEmptyDesc.
  ///
  /// In en, this message translates to:
  /// **'Save Wiki pages you want to revisit later.'**
  String get bookmarksEmptyDesc;

  /// No description provided for @onboardingNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get onboardingNotNow;

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to ArkLores'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeDesc.
  ///
  /// In en, this message translates to:
  /// **'An AI-enhanced reading and research tool for Arknights and Endfield lore fans.\n\n• Browse PRTS & Endfield Wikis\n• AI-assisted lore research, with sources from the original text\n• Read the stories and game records\n• A RAG knowledge base built from in-game data, so the sources are reliable'**
  String get onboardingWelcomeDesc;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardingGetStarted;

  /// No description provided for @onboardingApiTitle.
  ///
  /// In en, this message translates to:
  /// **'Configure the Ask AI API'**
  String get onboardingApiTitle;

  /// No description provided for @onboardingApiDesc.
  ///
  /// In en, this message translates to:
  /// **'ArkLores has no server: looking things up in the records and wikis happens on your phone, and the model runs at the AI provider. To use the model, configure an API.'**
  String get onboardingApiDesc;

  /// No description provided for @onboardingSaveContinue.
  ///
  /// In en, this message translates to:
  /// **'Save & Continue'**
  String get onboardingSaveContinue;

  /// No description provided for @onboardingConfigureLater.
  ///
  /// In en, this message translates to:
  /// **'Configure later'**
  String get onboardingConfigureLater;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingSkipGuide.
  ///
  /// In en, this message translates to:
  /// **'Skip the guide'**
  String get onboardingSkipGuide;

  /// No description provided for @onboardingAppearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get onboardingAppearanceTitle;

  /// No description provided for @onboardingAppearanceDesc.
  ///
  /// In en, this message translates to:
  /// **'Set the theme and the reading font.'**
  String get onboardingAppearanceDesc;

  /// No description provided for @onboardingProfileDesc.
  ///
  /// In en, this message translates to:
  /// **'What should we call you, Doctor? This sets the Doctor\'s name in the stories and records.'**
  String get onboardingProfileDesc;

  /// No description provided for @onboardingEmbeddingDesc.
  ///
  /// In en, this message translates to:
  /// **'The vector service builds the RAG knowledge base, for good AI answers and fuzzy search in the library. It can be left empty, but answers will be much worse.'**
  String get onboardingEmbeddingDesc;

  /// No description provided for @onboardingKbTitle.
  ///
  /// In en, this message translates to:
  /// **'Knowledge bases'**
  String get onboardingKbTitle;

  /// No description provided for @onboardingKbDesc.
  ///
  /// In en, this message translates to:
  /// **'Used for reading stories in the library and for Ask.'**
  String get onboardingKbDesc;

  /// No description provided for @onboardingWikiTitle.
  ///
  /// In en, this message translates to:
  /// **'Wiki sites'**
  String get onboardingWikiTitle;

  /// No description provided for @onboardingWikiDesc.
  ///
  /// In en, this message translates to:
  /// **'The Wiki tab shows these sites, and Ask looks things up in them. Their addresses can be changed and other sites added.'**
  String get onboardingWikiDesc;

  /// No description provided for @onboardingPortraitsDesc.
  ///
  /// In en, this message translates to:
  /// **'Character portraits, story CGs and dialogue backgrounds.'**
  String get onboardingPortraitsDesc;

  /// No description provided for @onboardingBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get onboardingBackgroundTitle;

  /// No description provided for @onboardingDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'All Set!'**
  String get onboardingDoneTitle;

  /// No description provided for @onboardingDoneDesc.
  ///
  /// In en, this message translates to:
  /// **'Everything can be changed in Settings. You can go through this guide again under Help & guide.'**
  String get onboardingDoneDesc;

  /// No description provided for @onboardingStartExploring.
  ///
  /// In en, this message translates to:
  /// **'Start Exploring'**
  String get onboardingStartExploring;

  /// No description provided for @backgroundAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep answering in the background'**
  String get backgroundAccessTitle;

  /// No description provided for @backgroundAccessBody.
  ///
  /// In en, this message translates to:
  /// **'ArkLores has no server of its own: calling the model, searching the knowledge base and putting the answer together all happen on this phone, and one question takes at least a few minutes. After you switch to another app, some systems (ColorOS, for example) freeze background apps within seconds; the connection drops and the answer stops.\n\nOnce ArkLores is exempt from battery optimization, it keeps running in the background while answering or downloading a knowledge base (shown in the notification bar).'**
  String get backgroundAccessBody;

  /// No description provided for @backgroundAccessAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get backgroundAccessAllow;

  /// No description provided for @backgroundAccessNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get backgroundAccessNotifications;

  /// No description provided for @backgroundAccessNotificationsDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows the progress of background work.'**
  String get backgroundAccessNotificationsDesc;

  /// No description provided for @backgroundAccessBattery.
  ///
  /// In en, this message translates to:
  /// **'Not restricted by battery optimisation'**
  String get backgroundAccessBattery;

  /// No description provided for @backgroundAccessBatteryDesc.
  ///
  /// In en, this message translates to:
  /// **'Answers and downloads are not frozen when you switch apps.'**
  String get backgroundAccessBatteryDesc;

  /// No description provided for @backgroundAccessGranted.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get backgroundAccessGranted;

  /// No description provided for @backgroundAccessGrant.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get backgroundAccessGrant;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersion;

  /// No description provided for @settingsKnowledgeCategory.
  ///
  /// In en, this message translates to:
  /// **'Knowledge & Library'**
  String get settingsKnowledgeCategory;

  /// No description provided for @settingsHelpGuide.
  ///
  /// In en, this message translates to:
  /// **'Help & Guide'**
  String get settingsHelpGuide;

  /// No description provided for @settingsHelpSectionCode.
  ///
  /// In en, this message translates to:
  /// **'HELP & GUIDE'**
  String get settingsHelpSectionCode;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'ARKLORES / {version}'**
  String settingsVersionLabel(String version);

  /// No description provided for @settingsShowOnboarding.
  ///
  /// In en, this message translates to:
  /// **'Show Onboarding Guide'**
  String get settingsShowOnboarding;

  /// No description provided for @settingsShowOnboardingDesc.
  ///
  /// In en, this message translates to:
  /// **'Go through the first-launch guide and configuration again'**
  String get settingsShowOnboardingDesc;

  /// No description provided for @updateVersionBuild.
  ///
  /// In en, this message translates to:
  /// **'{version} (build {build})'**
  String updateVersionBuild(String version, int build);

  /// No description provided for @updateAutoCheck.
  ///
  /// In en, this message translates to:
  /// **'Prompt for new versions'**
  String get updateAutoCheck;

  /// No description provided for @updateAutoCheckDesc.
  ///
  /// In en, this message translates to:
  /// **'Show an in-app dialog when a new version is available (checked at most once a day, never downloaded automatically); turn off to stop update prompts.'**
  String get updateAutoCheckDesc;

  /// No description provided for @updateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateCheck;

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You have the latest version.'**
  String get updateUpToDate;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'New version {version}'**
  String updateAvailable(String version);

  /// No description provided for @updateAvailableSize.
  ///
  /// In en, this message translates to:
  /// **'Package: {size}.'**
  String updateAvailableSize(String size);

  /// No description provided for @updateDownloadInstall.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get updateDownloadInstall;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {received} / {total}'**
  String updateDownloading(String received, String total);

  /// No description provided for @updateVerifying.
  ///
  /// In en, this message translates to:
  /// **'Checking the package…'**
  String get updateVerifying;

  /// No description provided for @updateCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get updateCancel;

  /// No description provided for @updateNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'To install the update, allow ArkLores to install apps.'**
  String get updateNeedsPermission;

  /// No description provided for @updateAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get updateAllow;

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'The installer is open.'**
  String get updateReady;

  /// No description provided for @updateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get updateInstall;

  /// No description provided for @updateRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get updateRetry;

  /// No description provided for @updateErrorCheck.
  ///
  /// In en, this message translates to:
  /// **'Could not read the update information. Check the network and retry.'**
  String get updateErrorCheck;

  /// No description provided for @updateErrorDownload.
  ///
  /// In en, this message translates to:
  /// **'The download did not finish. Please retry.'**
  String get updateErrorDownload;

  /// No description provided for @updateErrorChecksum.
  ///
  /// In en, this message translates to:
  /// **'The package content was wrong and has been deleted. Download it again.'**
  String get updateErrorChecksum;

  /// No description provided for @updateErrorInstall.
  ///
  /// In en, this message translates to:
  /// **'Could not open the installer.'**
  String get updateErrorInstall;

  /// No description provided for @updateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only the Android app can update itself in the app.'**
  String get updateUnsupported;

  /// No description provided for @updateFound.
  ///
  /// In en, this message translates to:
  /// **'New version {version}'**
  String updateFound(String version);

  /// No description provided for @updateFoundOpen.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get updateFoundOpen;

  /// No description provided for @updateFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'App update available'**
  String get updateFoundTitle;

  /// No description provided for @updateFoundBody.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready to download. Updates are never downloaded automatically.'**
  String updateFoundBody(String version);

  /// No description provided for @updateFoundMute.
  ///
  /// In en, this message translates to:
  /// **'Don\'t prompt for updates'**
  String get updateFoundMute;

  /// No description provided for @updateNotification.
  ///
  /// In en, this message translates to:
  /// **'Downloading the update'**
  String get updateNotification;

  /// No description provided for @aiTabAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask AI'**
  String get aiTabAsk;

  /// No description provided for @aiAskSource.
  ///
  /// In en, this message translates to:
  /// **'Searches the records in the knowledge base; with \"Wiki\" on it may also look things up in the wikis.'**
  String get aiAskSource;

  /// No description provided for @aiAskEmpty.
  ///
  /// In en, this message translates to:
  /// **'Ask anything you like. Judge for yourself whether an answer holds up, from the evidence it gives: it relies on the knowledge base and tends to look for what makes sense in the story rather than to think critically, so read it carefully.'**
  String get aiAskEmpty;

  /// No description provided for @aiInputExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get aiInputExpand;

  /// No description provided for @aiInputCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get aiInputCollapse;

  /// No description provided for @aiInputFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get aiInputFullscreen;

  /// No description provided for @aiInputExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get aiInputExitFullscreen;

  /// No description provided for @aiAskInputPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Ask anything…'**
  String get aiAskInputPlaceholder;

  /// No description provided for @aiAskSuggestionAmiya.
  ///
  /// In en, this message translates to:
  /// **'Outline the history of Reunion'**
  String get aiAskSuggestionAmiya;

  /// No description provided for @aiAskSuggestionVerify.
  ///
  /// In en, this message translates to:
  /// **'Is SilverAsh the public leader of Kjerag?'**
  String get aiAskSuggestionVerify;

  /// No description provided for @aiAskSuggestionInvestigate.
  ///
  /// In en, this message translates to:
  /// **'How did the Seaborn come to be?'**
  String get aiAskSuggestionInvestigate;

  /// No description provided for @aiAskError.
  ///
  /// In en, this message translates to:
  /// **'Failed to answer. Please retry.'**
  String get aiAskError;

  /// No description provided for @aiAskCanceled.
  ///
  /// In en, this message translates to:
  /// **'Answer canceled.'**
  String get aiAskCanceled;

  /// No description provided for @aiAnswerStatusAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get aiAnswerStatusAnswered;

  /// No description provided for @aiAnswerStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'May be incomplete'**
  String get aiAnswerStatusPartial;

  /// No description provided for @aiAnswerStatusNotCovered.
  ///
  /// In en, this message translates to:
  /// **'No source text found'**
  String get aiAnswerStatusNotCovered;

  /// No description provided for @aiInvestigationConfidence.
  ///
  /// In en, this message translates to:
  /// **'Confidence'**
  String get aiInvestigationConfidence;

  /// No description provided for @aiCitationLine.
  ///
  /// In en, this message translates to:
  /// **'line {line}'**
  String aiCitationLine(int line);

  /// No description provided for @aiCitationLines.
  ///
  /// In en, this message translates to:
  /// **'lines {start}–{end}'**
  String aiCitationLines(int start, int end);

  /// No description provided for @aiAnswerDetails.
  ///
  /// In en, this message translates to:
  /// **'Details / {count} points'**
  String aiAnswerDetails(int count);

  /// No description provided for @aiEvidenceSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} citations / {stories} stories'**
  String aiEvidenceSummary(int count, int stories);

  /// No description provided for @aiChapterCount.
  ///
  /// In en, this message translates to:
  /// **'{count} cited'**
  String aiChapterCount(int count);

  /// No description provided for @aiCitedRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get aiCitedRecord;

  /// No description provided for @aiCitedRecords.
  ///
  /// In en, this message translates to:
  /// **'{count} other records'**
  String aiCitedRecords(int count);

  /// No description provided for @aiCitedLinesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Original text unavailable (knowledge base missing or updated)'**
  String get aiCitedLinesUnavailable;

  /// No description provided for @aiStoryReaderTitle.
  ///
  /// In en, this message translates to:
  /// **'Original text'**
  String get aiStoryReaderTitle;

  /// No description provided for @aiCitationSources.
  ///
  /// In en, this message translates to:
  /// **'Sources {count}'**
  String aiCitationSources(int count);

  /// No description provided for @aiStoryReaderJumpBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the cited lines'**
  String get aiStoryReaderJumpBack;

  /// No description provided for @aiStoryReaderEnd.
  ///
  /// In en, this message translates to:
  /// **'End of chapter'**
  String get aiStoryReaderEnd;

  /// No description provided for @libraryTabMine.
  ///
  /// In en, this message translates to:
  /// **'References'**
  String get libraryTabMine;

  /// No description provided for @librarySearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get librarySearchTitle;

  /// No description provided for @librarySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chapters, entries, stage codes'**
  String get librarySearchHint;

  /// No description provided for @libraryContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get libraryContinue;

  /// No description provided for @libraryShelves.
  ///
  /// In en, this message translates to:
  /// **'Shelves'**
  String get libraryShelves;

  /// No description provided for @libraryViewAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryViewAll;

  /// No description provided for @shelfMain.
  ///
  /// In en, this message translates to:
  /// **'Main story'**
  String get shelfMain;

  /// No description provided for @shelfActivity.
  ///
  /// In en, this message translates to:
  /// **'Other events'**
  String get shelfActivity;

  /// No description provided for @shelfSideStory.
  ///
  /// In en, this message translates to:
  /// **'Side Story'**
  String get shelfSideStory;

  /// No description provided for @shelfMiniStory.
  ///
  /// In en, this message translates to:
  /// **'Story collections'**
  String get shelfMiniStory;

  /// No description provided for @shelfMemory.
  ///
  /// In en, this message translates to:
  /// **'Operators'**
  String get shelfMemory;

  /// No description provided for @shelfRoguelike.
  ///
  /// In en, this message translates to:
  /// **'Integrated Strategies'**
  String get shelfRoguelike;

  /// No description provided for @shelfSandbox.
  ///
  /// In en, this message translates to:
  /// **'Sandbox'**
  String get shelfSandbox;

  /// No description provided for @shelfCodex.
  ///
  /// In en, this message translates to:
  /// **'Codex'**
  String get shelfCodex;

  /// No description provided for @shelfOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get shelfOther;

  /// No description provided for @libraryOperatorRecords.
  ///
  /// In en, this message translates to:
  /// **'Operator records'**
  String get libraryOperatorRecords;

  /// No description provided for @libraryOperatorProfile.
  ///
  /// In en, this message translates to:
  /// **'Operator file'**
  String get libraryOperatorProfile;

  /// No description provided for @libraryAllEntries.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryAllEntries;

  /// No description provided for @libraryCountCollections.
  ///
  /// In en, this message translates to:
  /// **'{n} sets'**
  String libraryCountCollections(int n);

  /// No description provided for @libraryCountStories.
  ///
  /// In en, this message translates to:
  /// **'{n} stories'**
  String libraryCountStories(int n);

  /// No description provided for @libraryCountEntries.
  ///
  /// In en, this message translates to:
  /// **'{n} entries'**
  String libraryCountEntries(int n);

  /// No description provided for @libraryNotInstalledDesc.
  ///
  /// In en, this message translates to:
  /// **'Download or build it under Settings → Knowledge base; the stories and texts to read appear here. With no knowledge base, or a very old one, building takes a long time.'**
  String get libraryNotInstalledDesc;

  /// No description provided for @libraryOldSchemaTitle.
  ///
  /// In en, this message translates to:
  /// **'The knowledge base needs an update'**
  String get libraryOldSchemaTitle;

  /// No description provided for @libraryOldSchemaDesc.
  ///
  /// In en, this message translates to:
  /// **'This knowledge base is ancient. Please update it!'**
  String get libraryOldSchemaDesc;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get libraryEmpty;

  /// No description provided for @libraryStories.
  ///
  /// In en, this message translates to:
  /// **'Stories'**
  String get libraryStories;

  /// No description provided for @libraryOtherSections.
  ///
  /// In en, this message translates to:
  /// **'Related texts'**
  String get libraryOtherSections;

  /// No description provided for @libraryParts.
  ///
  /// In en, this message translates to:
  /// **'Unlocked stories'**
  String get libraryParts;

  /// No description provided for @libraryFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter this list'**
  String get libraryFilterHint;

  /// No description provided for @libraryFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get libraryFinished;

  /// No description provided for @storyReaderBattleDialogue.
  ///
  /// In en, this message translates to:
  /// **'In-battle dialogue'**
  String get storyReaderBattleDialogue;

  /// No description provided for @libraryReadTimes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Read once} other{Read {count} times}}'**
  String libraryReadTimes(int count);

  /// No description provided for @libraryRelated.
  ///
  /// In en, this message translates to:
  /// **'Related'**
  String get libraryRelated;

  /// No description provided for @libraryNoText.
  ///
  /// In en, this message translates to:
  /// **'No text'**
  String get libraryNoText;

  /// No description provided for @libraryNoResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get libraryNoResults;

  /// No description provided for @librarySearchCollections.
  ///
  /// In en, this message translates to:
  /// **'Story sets and topics'**
  String get librarySearchCollections;

  /// No description provided for @librarySearchEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get librarySearchEntries;

  /// No description provided for @storyReaderNext.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get storyReaderNext;

  /// No description provided for @storyReaderPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get storyReaderPrevious;

  /// No description provided for @storyReaderResumed.
  ///
  /// In en, this message translates to:
  /// **'Continue / line {line}'**
  String storyReaderResumed(int line);

  /// No description provided for @storyReaderSynopsis.
  ///
  /// In en, this message translates to:
  /// **'Official synopsis'**
  String get storyReaderSynopsis;

  /// No description provided for @materialsNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get materialsNew;

  /// No description provided for @materialsTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title (optional)'**
  String get materialsTitleHint;

  /// No description provided for @materialsBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get materialsBodyHint;

  /// No description provided for @materialsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get materialsSave;

  /// No description provided for @materialsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get materialsDelete;

  /// No description provided for @materialsEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get materialsEdit;

  /// No description provided for @materialsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this text?'**
  String get materialsDeleteConfirm;

  /// No description provided for @materialsChars.
  ///
  /// In en, this message translates to:
  /// **'{n} characters'**
  String materialsChars(int n);

  /// No description provided for @materialsDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get materialsDiscard;

  /// No description provided for @materialsDiscardAction.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get materialsDiscardAction;

  /// No description provided for @materialsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Try again.'**
  String get materialsSaveFailed;

  /// No description provided for @materialsIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose the materials Ask may consult; they are searched together with the game texts and the wikis.'**
  String get materialsIntro;

  /// No description provided for @materialsImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import file'**
  String get materialsImportFile;

  /// No description provided for @materialsPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste text'**
  String get materialsPaste;

  /// No description provided for @materialsImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'The file is empty. Choose one with text in it.'**
  String get materialsImportEmpty;

  /// No description provided for @materialsImportUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not read the file. Choose a UTF-8 Markdown or text file.'**
  String get materialsImportUnreadable;

  /// No description provided for @materialsPasteEmpty.
  ///
  /// In en, this message translates to:
  /// **'The clipboard holds no text to import.'**
  String get materialsPasteEmpty;

  /// No description provided for @materialsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get materialsRetry;

  /// No description provided for @materialsIncluded.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get materialsIncluded;

  /// No description provided for @materialsPersonal.
  ///
  /// In en, this message translates to:
  /// **'Your own'**
  String get materialsPersonal;

  /// No description provided for @materialsPersonalEmpty.
  ///
  /// In en, this message translates to:
  /// **'Save a note or import a text, then choose whether Ask uses it.'**
  String get materialsPersonalEmpty;

  /// No description provided for @materialsNewMaterial.
  ///
  /// In en, this message translates to:
  /// **'New material'**
  String get materialsNewMaterial;

  /// No description provided for @materialsIndexNotice.
  ///
  /// In en, this message translates to:
  /// **'When one of your own materials is on, its text is sent to the configured embedding service to be indexed. Edits to a material that is on are indexed again by themselves; a choice applies from the next question.'**
  String get materialsIndexNotice;

  /// No description provided for @materialsStateReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get materialsStateReady;

  /// No description provided for @materialsStateIndexing.
  ///
  /// In en, this message translates to:
  /// **'Indexing'**
  String get materialsStateIndexing;

  /// No description provided for @materialsStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Indexing failed'**
  String get materialsStateFailed;

  /// No description provided for @materialsStatePending.
  ///
  /// In en, this message translates to:
  /// **'To update'**
  String get materialsStatePending;

  /// No description provided for @materialsPolicy.
  ///
  /// In en, this message translates to:
  /// **'Source notes'**
  String get materialsPolicy;

  /// No description provided for @materialsRetryIndex.
  ///
  /// In en, this message translates to:
  /// **'Index again'**
  String get materialsRetryIndex;

  /// No description provided for @materialsCancelIndex.
  ///
  /// In en, this message translates to:
  /// **'Stop indexing'**
  String get materialsCancelIndex;

  /// No description provided for @materialsUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get materialsUntitled;

  /// No description provided for @materialsUsed.
  ///
  /// In en, this message translates to:
  /// **'Used by Ask'**
  String get materialsUsed;

  /// No description provided for @materialsUnused.
  ///
  /// In en, this message translates to:
  /// **'Not used by Ask'**
  String get materialsUnused;

  /// No description provided for @materialsUseSwitch.
  ///
  /// In en, this message translates to:
  /// **'Ask uses {title}'**
  String materialsUseSwitch(String title);

  /// No description provided for @materialsReaderTitle.
  ///
  /// In en, this message translates to:
  /// **'Material text'**
  String get materialsReaderTitle;

  /// No description provided for @materialsReaderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the material\'s text.'**
  String get materialsReaderFailed;

  /// No description provided for @materialsReaderMissing.
  ///
  /// In en, this message translates to:
  /// **'This version of the material\'s text is not here.'**
  String get materialsReaderMissing;

  /// No description provided for @materialsCitedOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the paragraphs Ask cited of this material are shown.'**
  String get materialsCitedOnly;

  /// No description provided for @materialsPolicyPresetFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the preset notes.'**
  String get materialsPolicyPresetFailed;

  /// No description provided for @materialsPolicyHint.
  ///
  /// In en, this message translates to:
  /// **'These notes help explain the material. They do not prove its text right and do not replace the search for what is relevant.'**
  String get materialsPolicyHint;

  /// No description provided for @materialsPolicyKind.
  ///
  /// In en, this message translates to:
  /// **'Kind of content'**
  String get materialsPolicyKind;

  /// No description provided for @materialsPolicyText.
  ///
  /// In en, this message translates to:
  /// **'Source, what the author knew, where it applies and its limits'**
  String get materialsPolicyText;

  /// No description provided for @materialsPolicyRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore the preset notes'**
  String get materialsPolicyRestore;

  /// No description provided for @readingHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently read'**
  String get readingHistoryTitle;

  /// No description provided for @readingHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing read yet.'**
  String get readingHistoryEmpty;

  /// No description provided for @readingHistoryPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} / {pages}'**
  String readingHistoryPage(Object page, Object pages);

  /// No description provided for @readingHistoryClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get readingHistoryClear;

  /// No description provided for @readingHistoryJumpTitle.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get readingHistoryJumpTitle;

  /// No description provided for @readingHistoryJumpHint.
  ///
  /// In en, this message translates to:
  /// **'1 – {pages}'**
  String readingHistoryJumpHint(int pages);

  /// No description provided for @readingHistoryJumpGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get readingHistoryJumpGo;

  /// No description provided for @readingHistoryClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear the whole reading history?'**
  String get readingHistoryClearConfirm;

  /// No description provided for @readingHistoryRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from history'**
  String get readingHistoryRemove;

  /// No description provided for @readingHistoryLine.
  ///
  /// In en, this message translates to:
  /// **'line {line}'**
  String readingHistoryLine(int line);

  /// No description provided for @aiStoryReaderMoved.
  ///
  /// In en, this message translates to:
  /// **'The text changed; showing the approximate place'**
  String get aiStoryReaderMoved;

  /// No description provided for @aiMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get aiMoreActions;

  /// No description provided for @aiThinkingProcess.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get aiThinkingProcess;

  /// No description provided for @aiDeepThinking.
  ///
  /// In en, this message translates to:
  /// **'Deep thinking'**
  String get aiDeepThinking;

  /// No description provided for @aiScrollToBottom.
  ///
  /// In en, this message translates to:
  /// **'Scroll to bottom'**
  String get aiScrollToBottom;

  /// No description provided for @aiInvestigationCoverage.
  ///
  /// In en, this message translates to:
  /// **'Coverage'**
  String get aiInvestigationCoverage;

  /// No description provided for @aiInvestigationRead.
  ///
  /// In en, this message translates to:
  /// **'read'**
  String get aiInvestigationRead;

  /// No description provided for @aiInvestigationMapped.
  ///
  /// In en, this message translates to:
  /// **'mapped'**
  String get aiInvestigationMapped;

  /// No description provided for @aiInvestigationSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get aiInvestigationSkipped;

  /// No description provided for @aiVerdictSupported.
  ///
  /// In en, this message translates to:
  /// **'Supported'**
  String get aiVerdictSupported;

  /// No description provided for @aiVerdictRefuted.
  ///
  /// In en, this message translates to:
  /// **'Refuted'**
  String get aiVerdictRefuted;

  /// No description provided for @aiVerdictUncertain.
  ///
  /// In en, this message translates to:
  /// **'Uncertain'**
  String get aiVerdictUncertain;

  /// No description provided for @aiVerdictUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot confirm'**
  String get aiVerdictUnavailable;

  /// No description provided for @aiVerdictSemantics.
  ///
  /// In en, this message translates to:
  /// **'Fact-check verdict: {verdict}'**
  String aiVerdictSemantics(String verdict);

  /// No description provided for @aiThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get aiThinking;

  /// No description provided for @aiReasoning.
  ///
  /// In en, this message translates to:
  /// **'Reasoning…'**
  String get aiReasoning;

  /// No description provided for @aiProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get aiProcessing;

  /// No description provided for @aiReasoningComplete.
  ///
  /// In en, this message translates to:
  /// **'Reasoning complete'**
  String get aiReasoningComplete;

  /// No description provided for @aiUsingTool.
  ///
  /// In en, this message translates to:
  /// **'Using tool: {tool}'**
  String aiUsingTool(String tool);

  /// No description provided for @aiWorkSummary.
  ///
  /// In en, this message translates to:
  /// **'{calls} lookups / {reads} stories read'**
  String aiWorkSummary(int calls, int reads);

  /// No description provided for @aiWorkHits.
  ///
  /// In en, this message translates to:
  /// **'{hits} hits / {stories} stories'**
  String aiWorkHits(int hits, int stories);

  /// No description provided for @aiWorkRows.
  ///
  /// In en, this message translates to:
  /// **'{count} rows'**
  String aiWorkRows(int count);

  /// No description provided for @aiWorkLines.
  ///
  /// In en, this message translates to:
  /// **'lines {start}–{end}'**
  String aiWorkLines(int start, int end);

  /// No description provided for @aiWorkNone.
  ///
  /// In en, this message translates to:
  /// **'nothing found'**
  String get aiWorkNone;

  /// No description provided for @aiWorkFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get aiWorkFailed;

  /// No description provided for @aiWorkPlanned.
  ///
  /// In en, this message translates to:
  /// **'planned'**
  String get aiWorkPlanned;

  /// No description provided for @aiWorkInContext.
  ///
  /// In en, this message translates to:
  /// **'already above'**
  String get aiWorkInContext;

  /// No description provided for @aiWorkNotRun.
  ///
  /// In en, this message translates to:
  /// **'not run'**
  String get aiWorkNotRun;

  /// No description provided for @aiWorkWikiDown.
  ///
  /// In en, this message translates to:
  /// **'wiki timed out'**
  String get aiWorkWikiDown;

  /// No description provided for @aiWorkChars.
  ///
  /// In en, this message translates to:
  /// **'{count} chars'**
  String aiWorkChars(int count);

  /// No description provided for @aiWorkRecord.
  ///
  /// In en, this message translates to:
  /// **'Record: {text}'**
  String aiWorkRecord(String text);

  /// No description provided for @aiWorkHelper.
  ///
  /// In en, this message translates to:
  /// **'Helper {number}'**
  String aiWorkHelper(int number);

  /// No description provided for @aiWorkStories.
  ///
  /// In en, this message translates to:
  /// **'{count} stories'**
  String aiWorkStories(int count);

  /// No description provided for @aiWorkGathered.
  ///
  /// In en, this message translates to:
  /// **'{given} of {located} stories'**
  String aiWorkGathered(int given, int located);

  /// No description provided for @aiStepsStatus.
  ///
  /// In en, this message translates to:
  /// **'{status} ({count} steps)'**
  String aiStepsStatus(String status, int count);

  /// No description provided for @aiRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get aiRetry;

  /// No description provided for @aiCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get aiCancel;

  /// No description provided for @aiSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get aiSend;

  /// No description provided for @aiSettingsRequired.
  ///
  /// In en, this message translates to:
  /// **'Please configure your Chat API Key in settings first to use AI features.'**
  String get aiSettingsRequired;

  /// No description provided for @aiSettingsGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings'**
  String get aiSettingsGoTo;

  /// No description provided for @aiClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear Chat'**
  String get aiClearHistory;

  /// No description provided for @aiClearHistoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to clear the chat history for this tab?'**
  String get aiClearHistoryConfirm;

  /// No description provided for @aiClearConfirmBtn.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get aiClearConfirmBtn;

  /// No description provided for @aiConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get aiConversations;

  /// No description provided for @aiConversationsAnswering.
  ///
  /// In en, this message translates to:
  /// **'Answering'**
  String get aiConversationsAnswering;

  /// No description provided for @aiConversationsAnsweringCount.
  ///
  /// In en, this message translates to:
  /// **'{count} answering'**
  String aiConversationsAnsweringCount(int count);

  /// No description provided for @aiConversationsRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get aiConversationsRecent;

  /// No description provided for @aiConversationsAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get aiConversationsAll;

  /// No description provided for @aiConversationsNone.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet. They appear here once you ask.'**
  String get aiConversationsNone;

  /// No description provided for @aiNewConversation.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get aiNewConversation;

  /// No description provided for @aiHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat History'**
  String get aiHistoryTitle;

  /// No description provided for @aiHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet.'**
  String get aiHistoryEmpty;

  /// No description provided for @aiHistoryCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get aiHistoryCurrent;

  /// No description provided for @aiHistoryDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get aiHistoryDelete;

  /// No description provided for @aiHistoryDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this conversation? This cannot be undone.'**
  String get aiHistoryDeleteConfirm;

  /// No description provided for @aiHistoryCorrupt.
  ///
  /// In en, this message translates to:
  /// **'Corrupt session file'**
  String get aiHistoryCorrupt;

  /// No description provided for @aiHistoryTurns.
  ///
  /// In en, this message translates to:
  /// **'{count} turns'**
  String aiHistoryTurns(int count);

  /// No description provided for @settingsWikiSources.
  ///
  /// In en, this message translates to:
  /// **'Wiki Sources'**
  String get settingsWikiSources;

  /// No description provided for @settingsWikiSourcesDesc.
  ///
  /// In en, this message translates to:
  /// **'Edit built-in Wiki URLs or add custom Wiki entries.'**
  String get settingsWikiSourcesDesc;

  /// No description provided for @wikiSourcesAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Wiki'**
  String get wikiSourcesAddTitle;

  /// No description provided for @wikiSourcesEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Wiki'**
  String get wikiSourcesEditTitle;

  /// No description provided for @wikiSourcesNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get wikiSourcesNameLabel;

  /// No description provided for @wikiSourcesIconUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Icon URL (optional)'**
  String get wikiSourcesIconUrlLabel;

  /// No description provided for @wikiSourcesEndfieldPreset.
  ///
  /// In en, this message translates to:
  /// **'Endfield Wiki presets'**
  String get wikiSourcesEndfieldPreset;

  /// No description provided for @wikiSourcesReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get wikiSourcesReset;

  /// No description provided for @wikiSourcesEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get wikiSourcesEdit;

  /// No description provided for @wikiSourcesDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get wikiSourcesDelete;

  /// No description provided for @wikiSourcesCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get wikiSourcesCancel;

  /// No description provided for @wikiSourcesSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get wikiSourcesSave;

  /// No description provided for @wikiSourcesNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a Wiki name.'**
  String get wikiSourcesNameRequired;

  /// No description provided for @wikiSourcesUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL.'**
  String get wikiSourcesUrlRequired;

  /// No description provided for @kbArknightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Arknights knowledge base'**
  String get kbArknightsTitle;

  /// No description provided for @kbCountLines.
  ///
  /// In en, this message translates to:
  /// **'{count} story lines'**
  String kbCountLines(String count);

  /// No description provided for @kbCountRecords.
  ///
  /// In en, this message translates to:
  /// **'{count} records'**
  String kbCountRecords(String count);

  /// No description provided for @kbDataVersion.
  ///
  /// In en, this message translates to:
  /// **'data version {commit}'**
  String kbDataVersion(String commit);

  /// No description provided for @kbLocalBuild.
  ///
  /// In en, this message translates to:
  /// **'Updated here'**
  String get kbLocalBuild;

  /// No description provided for @kbLocalBuildNote.
  ///
  /// In en, this message translates to:
  /// **'This knowledge base was updated on this device from the game data; it is newer than the last official one on this device.'**
  String get kbLocalBuildNote;

  /// No description provided for @kbBackToOfficial.
  ///
  /// In en, this message translates to:
  /// **'Back to the official one'**
  String get kbBackToOfficial;

  /// No description provided for @kbBackToOfficialTitle.
  ///
  /// In en, this message translates to:
  /// **'Go back to the official knowledge base?'**
  String get kbBackToOfficialTitle;

  /// No description provided for @kbBackToOfficialBody.
  ///
  /// In en, this message translates to:
  /// **'The official knowledge base published with the app is downloaded again and replaces the one updated on this device.'**
  String get kbBackToOfficialBody;

  /// No description provided for @kbEndfieldSourceNote.
  ///
  /// In en, this message translates to:
  /// **'There is no mature, regularly updated Endfield unpack, so the developer updates the Endfield knowledge base from time to time.'**
  String get kbEndfieldSourceNote;

  /// No description provided for @kbStatusError.
  ///
  /// In en, this message translates to:
  /// **'Failed to read GameData status: {error}'**
  String kbStatusError(String error);

  /// No description provided for @kbInstalled.
  ///
  /// In en, this message translates to:
  /// **'GameData main knowledge base installed'**
  String get kbInstalled;

  /// No description provided for @kbNoAssetUrl.
  ///
  /// In en, this message translates to:
  /// **'This build has no GameData release asset URL configured'**
  String get kbNoAssetUrl;

  /// No description provided for @kbErrorInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve the download URL. On a real device, make sure the phone can reach this GitHub / LAN URL.'**
  String get kbErrorInvalidUrl;

  /// No description provided for @kbConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to the server… (attempt {attempt})'**
  String kbConnecting(int attempt);

  /// No description provided for @kbVerifying.
  ///
  /// In en, this message translates to:
  /// **'Checking the file…'**
  String get kbVerifying;

  /// No description provided for @kbInstalling.
  ///
  /// In en, this message translates to:
  /// **'Unzipping and installing, about a minute or two. Please do not quit…'**
  String get kbInstalling;

  /// No description provided for @kbCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get kbCancelDownload;

  /// No description provided for @kbErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out. Check the network and try again; the downloaded part is kept.'**
  String get kbErrorTimeout;

  /// No description provided for @kbErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'The connection was interrupted (unstable network or GitHub temporarily unreachable). It was retried several times; the downloaded part is kept, and tapping Update resumes from there.'**
  String get kbErrorNetwork;

  /// No description provided for @kbErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'The knowledge base file was not found on the server. Please try again later.'**
  String get kbErrorNotFound;

  /// No description provided for @kbErrorChecksum.
  ///
  /// In en, this message translates to:
  /// **'GameData DB checksum failed. The file may be corrupted.'**
  String get kbErrorChecksum;

  /// No description provided for @kbDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to download the GameData main knowledge base: {error}'**
  String kbDownloadFailed(String error);

  /// No description provided for @kbNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get kbNotInstalled;

  /// No description provided for @kbDevAssetHint.
  ///
  /// In en, this message translates to:
  /// **'Download the published knowledge base (it is unpacked after download; keep about 1 GB of free space).'**
  String get kbDevAssetHint;

  /// No description provided for @kbUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'A newer official knowledge base is available. Tap Update to download it (keep about 1 GB of free space).'**
  String get kbUpdateAvailable;

  /// No description provided for @kbOriginOfficial.
  ///
  /// In en, this message translates to:
  /// **'official release'**
  String get kbOriginOfficial;

  /// No description provided for @kbOriginLocal.
  ///
  /// In en, this message translates to:
  /// **'updated on this device'**
  String get kbOriginLocal;

  /// No description provided for @kbUpdateNewerData.
  ///
  /// In en, this message translates to:
  /// **'The official knowledge base ({commit}) has newer game data than the one updated on this device. Tap “Update” to download it (keep about 1 GB free).'**
  String kbUpdateNewerData(String commit);

  /// No description provided for @kbUpdateSameData.
  ///
  /// In en, this message translates to:
  /// **'The official knowledge base now has the same game data. Tap “Update” to switch to it (all vectors included; keep about 1 GB free).'**
  String get kbUpdateSameData;

  /// No description provided for @kbBuildOfficialHasIt.
  ///
  /// In en, this message translates to:
  /// **'The official knowledge base is already at this commit: use “Update” above.'**
  String get kbBuildOfficialHasIt;

  /// No description provided for @kbDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get kbDownloading;

  /// No description provided for @kbDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get kbDownload;

  /// No description provided for @kbBuildSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Update from game data'**
  String get kbBuildSectionTitle;

  /// No description provided for @kbBuildSectionDesc.
  ///
  /// In en, this message translates to:
  /// **'The knowledge base on GitHub checks for updates automatically every hour and may lag behind the game. This pulls the latest unpacked data from Kengxxiao/ArknightsGameData and brings the knowledge base on this device up to the game\'s latest content. Requires network.'**
  String get kbBuildSectionDesc;

  /// No description provided for @kbBuildFullConfirm.
  ///
  /// In en, this message translates to:
  /// **'This update can only be a complete rebuild: about 170 MB to download, a long build, 1.5–2 GB of free space; and the new database has no vectors — the existing ones are lost and must be generated again with your own embedding service (at a cost).'**
  String get kbBuildFullConfirm;

  /// No description provided for @kbBuildFullConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Rebuild completely anyway'**
  String get kbBuildFullConfirmButton;

  /// No description provided for @kbBuildLatestCommit.
  ///
  /// In en, this message translates to:
  /// **'Latest commit'**
  String get kbBuildLatestCommit;

  /// No description provided for @kbBuildInstalledCommit.
  ///
  /// In en, this message translates to:
  /// **'Installed commit'**
  String get kbBuildInstalledCommit;

  /// No description provided for @kbBuildCheckUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get kbBuildCheckUpdates;

  /// No description provided for @kbBuildFromSource.
  ///
  /// In en, this message translates to:
  /// **'Pull and update'**
  String get kbBuildFromSource;

  /// No description provided for @kbBuildCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get kbBuildCancel;

  /// No description provided for @kbBuildChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking upstream commits…'**
  String get kbBuildChecking;

  /// No description provided for @kbBuildDownloadingZip.
  ///
  /// In en, this message translates to:
  /// **'Downloading source bundle (first time, large)…'**
  String get kbBuildDownloadingZip;

  /// No description provided for @kbBuildDownloadingChanges.
  ///
  /// In en, this message translates to:
  /// **'Downloading incremental changes…'**
  String get kbBuildDownloadingChanges;

  /// No description provided for @kbBuildExtracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting and filtering source data…'**
  String get kbBuildExtracting;

  /// No description provided for @kbBuildSwapping.
  ///
  /// In en, this message translates to:
  /// **'Replacing the knowledge base…'**
  String get kbBuildSwapping;

  /// No description provided for @kbBuildStageStart.
  ///
  /// In en, this message translates to:
  /// **'Preparing build'**
  String get kbBuildStageStart;

  /// No description provided for @kbBuildStageCopy.
  ///
  /// In en, this message translates to:
  /// **'Copying existing database'**
  String get kbBuildStageCopy;

  /// No description provided for @kbBuildStageIncremental.
  ///
  /// In en, this message translates to:
  /// **'Applying incremental changes'**
  String get kbBuildStageIncremental;

  /// No description provided for @kbBuildStageProfiles.
  ///
  /// In en, this message translates to:
  /// **'Importing character profiles'**
  String get kbBuildStageProfiles;

  /// No description provided for @kbBuildStageVoices.
  ///
  /// In en, this message translates to:
  /// **'Importing voices'**
  String get kbBuildStageVoices;

  /// No description provided for @kbBuildStageStructured.
  ///
  /// In en, this message translates to:
  /// **'Importing structured tables'**
  String get kbBuildStageStructured;

  /// No description provided for @kbBuildStageStories.
  ///
  /// In en, this message translates to:
  /// **'Importing stories'**
  String get kbBuildStageStories;

  /// No description provided for @kbBuildStageCompact.
  ///
  /// In en, this message translates to:
  /// **'Removing data no longer used…'**
  String get kbBuildStageCompact;

  /// No description provided for @kbBuildIncrementalDone.
  ///
  /// In en, this message translates to:
  /// **'Incremental update complete; the knowledge base has been replaced.'**
  String get kbBuildIncrementalDone;

  /// No description provided for @kbBuildFullDone.
  ///
  /// In en, this message translates to:
  /// **'Full build complete; the knowledge base has been replaced.'**
  String get kbBuildFullDone;

  /// No description provided for @kbBuildError.
  ///
  /// In en, this message translates to:
  /// **'Build failed'**
  String get kbBuildError;

  /// No description provided for @kbBuildTokenTitle.
  ///
  /// In en, this message translates to:
  /// **'GitHub token (optional)'**
  String get kbBuildTokenTitle;

  /// No description provided for @kbBuildTokenDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter a GitHub Personal Access Token (ghp_… or github_pat_…) to greatly raise how often the repository can be read. Without one, the knowledge base may fail to build.'**
  String get kbBuildTokenDesc;

  /// No description provided for @kbBuildTokenPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Paste GitHub token'**
  String get kbBuildTokenPlaceholder;

  /// No description provided for @kbBuildTokenSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get kbBuildTokenSave;

  /// No description provided for @kbBuildTokenSaved.
  ///
  /// In en, this message translates to:
  /// **'GitHub token saved.'**
  String get kbBuildTokenSaved;

  /// No description provided for @kbBuildTokenCleared.
  ///
  /// In en, this message translates to:
  /// **'GitHub token cleared.'**
  String get kbBuildTokenCleared;

  /// No description provided for @kbBuildTokenSetHint.
  ///
  /// In en, this message translates to:
  /// **'GitHub token set (quota 5000/hr)'**
  String get kbBuildTokenSetHint;

  /// No description provided for @wikiLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Wiki page failed to load'**
  String get wikiLoadFailed;

  /// No description provided for @wikiRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get wikiRetry;

  /// No description provided for @wikiErrorDns.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve the Wiki domain. Check your network, DNS, or proxy and retry.'**
  String get wikiErrorDns;

  /// No description provided for @wikiErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out.'**
  String get wikiErrorTimeout;

  /// No description provided for @wikiErrorOffline.
  ///
  /// In en, this message translates to:
  /// **'The device currently has no network connection.'**
  String get wikiErrorOffline;

  /// No description provided for @kbBuildChangeSummary.
  ///
  /// In en, this message translates to:
  /// **'Upstream has updates: {stories} story files, {tables} data tables, {levels} level files.'**
  String kbBuildChangeSummary(int stories, int tables, int levels);

  /// No description provided for @kbBuildNoChanges.
  ///
  /// In en, this message translates to:
  /// **'Nothing upstream concerns the knowledge base; no update needed.'**
  String get kbBuildNoChanges;

  /// No description provided for @kbBuildTooManyChanges.
  ///
  /// In en, this message translates to:
  /// **'Too much changed upstream to apply file by file; Build will rebuild completely instead (about 170 MB to download, takes a while).'**
  String get kbBuildTooManyChanges;

  /// No description provided for @kbBuildDownloadingContext.
  ///
  /// In en, this message translates to:
  /// **'Downloading the data tables the update needs…'**
  String get kbBuildDownloadingContext;

  /// No description provided for @kbBuildReportTitle.
  ///
  /// In en, this message translates to:
  /// **'What this update changed'**
  String get kbBuildReportTitle;

  /// No description provided for @kbBuildReportStories.
  ///
  /// In en, this message translates to:
  /// **'Story files: {added} added, {changed} changed, {removed} removed'**
  String kbBuildReportStories(int added, int changed, int removed);

  /// No description provided for @kbBuildReportEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries: {text}'**
  String kbBuildReportEntries(String text);

  /// No description provided for @kbBuildReportNew.
  ///
  /// In en, this message translates to:
  /// **'New collections: {names}'**
  String kbBuildReportNew(String names);

  /// No description provided for @kbBuildReportVectors.
  ///
  /// In en, this message translates to:
  /// **'{count} vectors became invalid because their story changed; you can add them above under Semantic search.'**
  String kbBuildReportVectors(int count);

  /// No description provided for @kbVectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Semantic search (vectors)'**
  String get kbVectorTitle;

  /// No description provided for @kbVectorSummary.
  ///
  /// In en, this message translates to:
  /// **'{stories} story vectors / {records} record vectors'**
  String kbVectorSummary(int stories, int records);

  /// No description provided for @kbVectorComplete.
  ///
  /// In en, this message translates to:
  /// **'complete'**
  String get kbVectorComplete;

  /// No description provided for @kbVectorDesc.
  ///
  /// In en, this message translates to:
  /// **'Vectors let search match stories and records (archives, voice lines, descriptions) by meaning, not only by exact words. Everything works without them; that text just gets keyword search only. Vectors only locate; the evidence of an answer is still the original text.'**
  String get kbVectorDesc;

  /// No description provided for @kbVectorRecordStatus.
  ///
  /// In en, this message translates to:
  /// **'{vectors} record vectors'**
  String kbVectorRecordStatus(int vectors);

  /// No description provided for @kbVectorPendingRecords.
  ///
  /// In en, this message translates to:
  /// **'Of which records (archives, voice lines, descriptions): {chunks} chunks'**
  String kbVectorPendingRecords(int chunks);

  /// No description provided for @kbVectorRunningRecords.
  ///
  /// In en, this message translates to:
  /// **'Generating record vectors: {done} / {total} chunks'**
  String kbVectorRunningRecords(int done, int total);

  /// No description provided for @kbVectorStatus.
  ///
  /// In en, this message translates to:
  /// **'{vectors} vectors covering {stories} stories'**
  String kbVectorStatus(int vectors, int stories);

  /// No description provided for @kbVectorNone.
  ///
  /// In en, this message translates to:
  /// **'No vectors yet'**
  String get kbVectorNone;

  /// No description provided for @kbVectorPending.
  ///
  /// In en, this message translates to:
  /// **'To generate: {stories} stories, about {chunks} chunks, about {tokens}×10k tokens'**
  String kbVectorPending(int stories, int chunks, String tokens);

  /// No description provided for @kbVectorCost.
  ///
  /// In en, this message translates to:
  /// **'About ¥{yuan} at Bailian\'s price (an estimate only; your provider\'s bill decides, and other providers charge differently: convert from the token count)'**
  String kbVectorCost(String yuan);

  /// No description provided for @kbVectorUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Every story and record has vectors; nothing to update.'**
  String get kbVectorUpToDate;

  /// No description provided for @kbVectorFirstBuild.
  ///
  /// In en, this message translates to:
  /// **'This generates vectors for all stories, which costs and takes far more than an incremental update.'**
  String get kbVectorFirstBuild;

  /// No description provided for @kbVectorConfigure.
  ///
  /// In en, this message translates to:
  /// **'Configure the vector service first: Settings → API settings → Vectors (default Bailian {model}, {dims} dimensions, needs that service\'s API key).'**
  String kbVectorConfigure(String model, int dims);

  /// No description provided for @kbVectorMismatch.
  ///
  /// In en, this message translates to:
  /// **'Existing vectors come from {have}, the configuration says {want}. They cannot be mixed: set the vector settings back to {have}.'**
  String kbVectorMismatch(String have, String want);

  /// No description provided for @kbVectorStart.
  ///
  /// In en, this message translates to:
  /// **'Generate vectors'**
  String get kbVectorStart;

  /// No description provided for @kbVectorRefresh.
  ///
  /// In en, this message translates to:
  /// **'Recalculate'**
  String get kbVectorRefresh;

  /// No description provided for @kbVectorRunning.
  ///
  /// In en, this message translates to:
  /// **'Generating vectors: {done} / {total} stories ({chunks} chunks)'**
  String kbVectorRunning(int done, int total, int chunks);

  /// No description provided for @kbVectorDone.
  ///
  /// In en, this message translates to:
  /// **'Generated {chunks} chunks; the provider counted {tokens} tokens.'**
  String kbVectorDone(int chunks, int tokens);

  /// No description provided for @kbVectorCancel.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get kbVectorCancel;

  /// No description provided for @kbVectorConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate vectors for all stories?'**
  String get kbVectorConfirmTitle;

  /// No description provided for @kbVectorConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'About {stories} stories, {chunks} chunks, {tokens}×10k tokens. This costs money at your vector service. You can stop any time; finished stories are kept.'**
  String kbVectorConfirmBody(int stories, int chunks, String tokens);

  /// No description provided for @kbVectorConfirm.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get kbVectorConfirm;

  /// No description provided for @lineKindSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get lineKindSubtitle;

  /// No description provided for @lineKindDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get lineKindDocument;

  /// No description provided for @lineKindChoice.
  ///
  /// In en, this message translates to:
  /// **'Choice'**
  String get lineKindChoice;

  /// No description provided for @lineKindTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get lineKindTitle;

  /// No description provided for @lineKindTutorial.
  ///
  /// In en, this message translates to:
  /// **'Tutorial'**
  String get lineKindTutorial;

  /// No description provided for @aiAnswerOptions.
  ///
  /// In en, this message translates to:
  /// **'Answer options'**
  String get aiAnswerOptions;

  /// No description provided for @aiAnswerReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get aiAnswerReview;

  /// No description provided for @aiAnswerReviewHint.
  ///
  /// In en, this message translates to:
  /// **'Another model reads this answer as a reader and raises questions; they are checked in the text and answered below (a few more calls)'**
  String get aiAnswerReviewHint;

  /// No description provided for @aiReviewRequest.
  ///
  /// In en, this message translates to:
  /// **'Review the answer above'**
  String get aiReviewRequest;

  /// No description provided for @aiAnswerDigest.
  ///
  /// In en, this message translates to:
  /// **'Digest'**
  String get aiAnswerDigest;

  /// No description provided for @aiAnswerDigestHint.
  ///
  /// In en, this message translates to:
  /// **'Add a few summary paragraphs above this answer, the details folded below (one more call)'**
  String get aiAnswerDigestHint;

  /// No description provided for @aiAnswerWiki.
  ///
  /// In en, this message translates to:
  /// **'Wiki'**
  String get aiAnswerWiki;

  /// No description provided for @aiAnswerWikiShort.
  ///
  /// In en, this message translates to:
  /// **'Search PRTS / Warfarin online; cited as wiki'**
  String get aiAnswerWikiShort;

  /// No description provided for @aiAnswerDelegate.
  ///
  /// In en, this message translates to:
  /// **'Sub-agents'**
  String get aiAnswerDelegate;

  /// No description provided for @aiAnswerDelegateShort.
  ///
  /// In en, this message translates to:
  /// **'Parallel search for wide questions; costs more'**
  String get aiAnswerDelegateShort;

  /// No description provided for @aiDeepThinkingShort.
  ///
  /// In en, this message translates to:
  /// **'Think before answering: slower, more tokens'**
  String get aiDeepThinkingShort;

  /// No description provided for @aiNoVectorWarning.
  ///
  /// In en, this message translates to:
  /// **'No embedding service configured: keyword search only, answers will be markedly worse. Set one up in Settings.'**
  String get aiNoVectorWarning;

  /// No description provided for @aiCitedWiki.
  ///
  /// In en, this message translates to:
  /// **'Wiki'**
  String get aiCitedWiki;

  /// No description provided for @aiCitedWikiPages.
  ///
  /// In en, this message translates to:
  /// **'{count} wiki pages'**
  String aiCitedWikiPages(int count);

  /// No description provided for @aiCitedMaterial.
  ///
  /// In en, this message translates to:
  /// **'Material'**
  String get aiCitedMaterial;

  /// No description provided for @aiCitedMaterials.
  ///
  /// In en, this message translates to:
  /// **'{count} materials'**
  String aiCitedMaterials(int count);

  /// No description provided for @aiNameLinks.
  ///
  /// In en, this message translates to:
  /// **'Name underlines'**
  String get aiNameLinks;

  /// No description provided for @aiBlockNameQuestion.
  ///
  /// In en, this message translates to:
  /// **'Stop underlining this name?'**
  String get aiBlockNameQuestion;

  /// No description provided for @aiBlockNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Answers will leave it plain. You can undo this in Settings.'**
  String get aiBlockNameDesc;

  /// No description provided for @aiBlockNameConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get aiBlockNameConfirm;

  /// No description provided for @aiBlockNameCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get aiBlockNameCancel;

  /// No description provided for @aiCitationParagraph.
  ///
  /// In en, this message translates to:
  /// **'¶{n}'**
  String aiCitationParagraph(int n);

  /// No description provided for @aiCitationParagraphs.
  ///
  /// In en, this message translates to:
  /// **'¶{start}–{end}'**
  String aiCitationParagraphs(int start, int end);

  /// No description provided for @aiWikiOpen.
  ///
  /// In en, this message translates to:
  /// **'Open in Wiki'**
  String get aiWikiOpen;

  /// No description provided for @aiWikiVersion.
  ///
  /// In en, this message translates to:
  /// **'{site} / version read on {date}'**
  String aiWikiVersion(String site, String date);

  /// No description provided for @aiWikiSecondary.
  ///
  /// In en, this message translates to:
  /// **'Wikis are written by the community: a secondary source. Where they differ from the game text, the game text wins.'**
  String get aiWikiSecondary;

  /// No description provided for @aiWikiPageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This version of the page is not kept on this device (the question may have been asked elsewhere); open the current version in the Wiki.'**
  String get aiWikiPageUnavailable;

  /// No description provided for @aiWorkWikiPages.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String aiWorkWikiPages(int count);

  /// No description provided for @aiWorkParagraphs.
  ///
  /// In en, this message translates to:
  /// **'¶{start}–{end}'**
  String aiWorkParagraphs(int start, int end);

  /// No description provided for @librarySearchIn.
  ///
  /// In en, this message translates to:
  /// **'In “{name}”'**
  String librarySearchIn(String name);

  /// No description provided for @librarySearchEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Search the whole library'**
  String get librarySearchEverywhere;

  /// No description provided for @librarySearchNoNameMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing is named “{query}”; below are close names and texts that contain it'**
  String librarySearchNoNameMatch(String query);

  /// No description provided for @librarySearchSimilar.
  ///
  /// In en, this message translates to:
  /// **'Close names'**
  String get librarySearchSimilar;

  /// No description provided for @librarySearchMentions.
  ///
  /// In en, this message translates to:
  /// **'In the text'**
  String get librarySearchMentions;

  /// No description provided for @librarySearchNoMentions.
  ///
  /// In en, this message translates to:
  /// **'Not found in the texts'**
  String get librarySearchNoMentions;

  /// No description provided for @libraryWordCount.
  ///
  /// In en, this message translates to:
  /// **'{n} characters'**
  String libraryWordCount(String n);

  /// No description provided for @librarySortTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get librarySortTime;

  /// No description provided for @librarySortWords.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get librarySortWords;

  /// No description provided for @librarySortStoryline.
  ///
  /// In en, this message translates to:
  /// **'Storyline'**
  String get librarySortStoryline;

  /// No description provided for @storylineOther.
  ///
  /// In en, this message translates to:
  /// **'Other Stories'**
  String get storylineOther;

  /// No description provided for @storylinePrequel.
  ///
  /// In en, this message translates to:
  /// **'Prequel'**
  String get storylinePrequel;

  /// No description provided for @storylineSequel.
  ///
  /// In en, this message translates to:
  /// **'Sequel'**
  String get storylineSequel;

  /// No description provided for @storylineContinuousHint.
  ///
  /// In en, this message translates to:
  /// **'Chronological story arc'**
  String get storylineContinuousHint;

  /// No description provided for @storylineDiscreteHint.
  ///
  /// In en, this message translates to:
  /// **'Standalone themed stories'**
  String get storylineDiscreteHint;

  /// No description provided for @storyArchivesTitle.
  ///
  /// In en, this message translates to:
  /// **'Story Archives'**
  String get storyArchivesTitle;

  /// No description provided for @storyArchivesMovement.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get storyArchivesMovement;

  /// No description provided for @storyArchivesMovementDesc.
  ///
  /// In en, this message translates to:
  /// **'{n} storylines across Main, SideStory & Mini-Stories'**
  String storyArchivesMovementDesc(int n);

  /// No description provided for @storyArchivesCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get storyArchivesCategories;

  /// No description provided for @storyArchivesCategoriesDesc.
  ///
  /// In en, this message translates to:
  /// **'Main Theme · SideStory · Mini-Stories'**
  String get storyArchivesCategoriesDesc;

  /// No description provided for @storyArchivesAllTitle.
  ///
  /// In en, this message translates to:
  /// **'All Stories'**
  String get storyArchivesAllTitle;

  /// No description provided for @collectionArtSpoilerTitle.
  ///
  /// In en, this message translates to:
  /// **'May contain spoilers'**
  String get collectionArtSpoilerTitle;

  /// No description provided for @collectionArtSpoilerBody.
  ///
  /// In en, this message translates to:
  /// **'These pictures come from the stories and may give away what you have not read yet.'**
  String get collectionArtSpoilerBody;

  /// No description provided for @collectionArtSpoilerGo.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get collectionArtSpoilerGo;

  /// No description provided for @portraitSet.
  ///
  /// In en, this message translates to:
  /// **'Set {n}'**
  String portraitSet(int n);

  /// No description provided for @portraitTotalLines.
  ///
  /// In en, this message translates to:
  /// **'{n} lines total'**
  String portraitTotalLines(int n);

  /// No description provided for @portraitUsage.
  ///
  /// In en, this message translates to:
  /// **'{stories} stories · {lines} lines'**
  String portraitUsage(int stories, int lines);

  /// No description provided for @portraitOutfit.
  ///
  /// In en, this message translates to:
  /// **'Outfit {n}'**
  String portraitOutfit(int n);

  /// No description provided for @portraitThumbsExpand.
  ///
  /// In en, this message translates to:
  /// **'Show all thumbnails'**
  String get portraitThumbsExpand;

  /// No description provided for @portraitThumbsCollapse.
  ///
  /// In en, this message translates to:
  /// **'Hide thumbnails'**
  String get portraitThumbsCollapse;

  /// No description provided for @storyReaderContents.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get storyReaderContents;

  /// No description provided for @librarySearchSemantic.
  ///
  /// In en, this message translates to:
  /// **'Find stories by meaning'**
  String get librarySearchSemantic;

  /// No description provided for @librarySearchSemanticTitle.
  ///
  /// In en, this message translates to:
  /// **'Stories close in meaning'**
  String get librarySearchSemanticTitle;

  /// No description provided for @librarySearchSemanticNeedsService.
  ///
  /// In en, this message translates to:
  /// **'Set up an embedding service to find stories by meaning (Settings → API settings → Embedding)'**
  String get librarySearchSemanticNeedsService;

  /// No description provided for @librarySearchSemanticNoVectors.
  ///
  /// In en, this message translates to:
  /// **'This knowledge base has no story vectors (they can be made on the knowledge base page)'**
  String get librarySearchSemanticNoVectors;

  /// No description provided for @librarySearchSemanticOtherModel.
  ///
  /// In en, this message translates to:
  /// **'The knowledge base’s vectors were made with another embedding model than the one configured'**
  String get librarySearchSemanticOtherModel;

  /// No description provided for @librarySearchSemanticFailed.
  ///
  /// In en, this message translates to:
  /// **'The embedding service request failed'**
  String get librarySearchSemanticFailed;

  /// No description provided for @librarySearchMatchCount.
  ///
  /// In en, this message translates to:
  /// **'{n} matches'**
  String librarySearchMatchCount(int n);

  /// No description provided for @librarySearchFurther.
  ///
  /// In en, this message translates to:
  /// **'Search for “{query}” (close names and texts too)'**
  String librarySearchFurther(String query);

  /// No description provided for @storyReaderFindHint.
  ///
  /// In en, this message translates to:
  /// **'Find in this story'**
  String get storyReaderFindHint;

  /// No description provided for @storyReaderFindEmpty.
  ///
  /// In en, this message translates to:
  /// **'Type a name or a word: the lines of this story that have it are listed here; tap one to go to it.'**
  String get storyReaderFindEmpty;

  /// No description provided for @gameArknights.
  ///
  /// In en, this message translates to:
  /// **'Arknights'**
  String get gameArknights;

  /// No description provided for @gameEndfield.
  ///
  /// In en, this message translates to:
  /// **'Endfield'**
  String get gameEndfield;

  /// No description provided for @launchTagline.
  ///
  /// In en, this message translates to:
  /// **'Story reader and Q&A'**
  String get launchTagline;

  /// No description provided for @libraryGameMissing.
  ///
  /// In en, this message translates to:
  /// **'{game} knowledge base not installed'**
  String libraryGameMissing(String game);

  /// No description provided for @kbEndfieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Endfield knowledge base'**
  String get kbEndfieldTitle;

  /// No description provided for @libraryFigureStories.
  ///
  /// In en, this message translates to:
  /// **'Stories'**
  String get libraryFigureStories;

  /// No description provided for @libraryFigureCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get libraryFigureCollections;

  /// No description provided for @libraryFigureEntries.
  ///
  /// In en, this message translates to:
  /// **'Codex entries'**
  String get libraryFigureEntries;

  /// No description provided for @libraryOpenKnowledgeBase.
  ///
  /// In en, this message translates to:
  /// **'Open knowledge base'**
  String get libraryOpenKnowledgeBase;

  /// No description provided for @wikiTools.
  ///
  /// In en, this message translates to:
  /// **'Page tools'**
  String get wikiTools;

  /// No description provided for @wikiToolsClose.
  ///
  /// In en, this message translates to:
  /// **'Close page tools'**
  String get wikiToolsClose;

  /// No description provided for @wikiZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Smaller text'**
  String get wikiZoomOut;

  /// No description provided for @wikiZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Larger text'**
  String get wikiZoomIn;

  /// No description provided for @wikiRefresh.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get wikiRefresh;

  /// No description provided for @wikiDarkPage.
  ///
  /// In en, this message translates to:
  /// **'Dark page'**
  String get wikiDarkPage;

  /// No description provided for @wikiBookmarkAdd.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get wikiBookmarkAdd;

  /// No description provided for @wikiBookmarkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get wikiBookmarkRemove;

  /// No description provided for @bookmarksRemoved.
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get bookmarksRemoved;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @bookmarksDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get bookmarksDelete;

  /// No description provided for @bookmarksOtherSite.
  ///
  /// In en, this message translates to:
  /// **'A removed site'**
  String get bookmarksOtherSite;

  /// No description provided for @graphDefaultMode.
  ///
  /// In en, this message translates to:
  /// **'Default graph view'**
  String get graphDefaultMode;

  /// No description provided for @graphLandscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape graph'**
  String get graphLandscape;

  /// No description provided for @graphPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait list'**
  String get graphPortrait;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsThemeSystemShort.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystemShort;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'Light or dark, as the system is'**
  String get settingsThemeSystem;

  /// No description provided for @settingsReadingFont.
  ///
  /// In en, this message translates to:
  /// **'Reading font'**
  String get settingsReadingFont;

  /// No description provided for @settingsReadingFontDesc.
  ///
  /// In en, this message translates to:
  /// **'The font of stories, files and answers'**
  String get settingsReadingFontDesc;

  /// No description provided for @settingsReadingFontSans.
  ///
  /// In en, this message translates to:
  /// **'Sans'**
  String get settingsReadingFontSans;

  /// No description provided for @settingsReadingFontKai.
  ///
  /// In en, this message translates to:
  /// **'LXGW WenKai'**
  String get settingsReadingFontKai;

  /// No description provided for @apiSettingsShowKey.
  ///
  /// In en, this message translates to:
  /// **'Show key'**
  String get apiSettingsShowKey;

  /// No description provided for @apiSettingsHideKey.
  ///
  /// In en, this message translates to:
  /// **'Hide key'**
  String get apiSettingsHideKey;

  /// No description provided for @wikiSourcesResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'The sites go back to the built-in list; added sites are removed.'**
  String get wikiSourcesResetConfirm;

  /// No description provided for @aiConfigRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up the chat service first'**
  String get aiConfigRequiredTitle;

  /// No description provided for @aiAskTry.
  ///
  /// In en, this message translates to:
  /// **'Try asking'**
  String get aiAskTry;

  /// No description provided for @settingsContextWarnTokens.
  ///
  /// In en, this message translates to:
  /// **'Context warning threshold'**
  String get settingsContextWarnTokens;

  /// No description provided for @settingsContextWarnTokensDesc.
  ///
  /// In en, this message translates to:
  /// **'Warn when a conversation exceeds this value.'**
  String get settingsContextWarnTokensDesc;

  /// No description provided for @settingsCompactPercent.
  ///
  /// In en, this message translates to:
  /// **'Auto-compaction point'**
  String get settingsCompactPercent;

  /// No description provided for @settingsCompactPercentDesc.
  ///
  /// In en, this message translates to:
  /// **'When the context reaches this share of the warning threshold, earlier content is compacted into notes.'**
  String get settingsCompactPercentDesc;

  /// No description provided for @settingsTokenPrices.
  ///
  /// In en, this message translates to:
  /// **'Answer cost'**
  String get settingsTokenPrices;

  /// No description provided for @settingsTokenPricesDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter your model service\'s prices to see what each question cost under its answer.'**
  String get settingsTokenPricesDesc;

  /// No description provided for @settingsTokenPricesUnset.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsTokenPricesUnset;

  /// No description provided for @tokenPricesIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter the prices from your model service\'s price list, per million tokens, in any currency; the cost under answers uses the same unit. Leave them empty to show no cost. The cost is worked out with the prices as they are now, so changing them changes the cost of earlier answers too. Embedding requests cost too little and are not included.'**
  String get tokenPricesIntro;

  /// No description provided for @tokenPricesInput.
  ///
  /// In en, this message translates to:
  /// **'Input price (per million tokens)'**
  String get tokenPricesInput;

  /// No description provided for @tokenPricesOutput.
  ///
  /// In en, this message translates to:
  /// **'Output price (per million tokens)'**
  String get tokenPricesOutput;

  /// No description provided for @tokenPricesCached.
  ///
  /// In en, this message translates to:
  /// **'Cached input (% of the input price)'**
  String get tokenPricesCached;

  /// No description provided for @tokenPricesCachedHint.
  ///
  /// In en, this message translates to:
  /// **'20 means cached input costs 20% of the input price. Empty means 100%: no discount on cached input.'**
  String get tokenPricesCachedHint;

  /// No description provided for @tokenPricesInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of 0 or more'**
  String get tokenPricesInvalid;

  /// No description provided for @tokenPricesCachedInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 0 to 100'**
  String get tokenPricesCachedInvalid;

  /// No description provided for @tokenPricesSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get tokenPricesSaved;

  /// No description provided for @settingsSkipOperatorNames.
  ///
  /// In en, this message translates to:
  /// **'Leave operator names plain in answers'**
  String get settingsSkipOperatorNames;

  /// No description provided for @settingsSkipOperatorNamesDesc.
  ///
  /// In en, this message translates to:
  /// **'When on, operators\' names in answers are not underlined and do not open their portraits; other characters still do.'**
  String get settingsSkipOperatorNamesDesc;

  /// No description provided for @settingsNameLinks.
  ///
  /// In en, this message translates to:
  /// **'Underline names'**
  String get settingsNameLinks;

  /// No description provided for @settingsNameLinksDesc.
  ///
  /// In en, this message translates to:
  /// **'Names of characters with a portrait are underlined in answers and story lines, and open it. The Ask top bar and the reader\'s tools have this switch too.'**
  String get settingsNameLinksDesc;

  /// No description provided for @settingsBlockedNames.
  ///
  /// In en, this message translates to:
  /// **'Names left plain'**
  String get settingsBlockedNames;

  /// No description provided for @settingsBlockedNamesDesc.
  ///
  /// In en, this message translates to:
  /// **'These names are never underlined. Long-press an underlined name in an answer to add it.'**
  String get settingsBlockedNamesDesc;

  /// No description provided for @settingsBlockedNamesCount.
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String settingsBlockedNamesCount(int count);

  /// No description provided for @blockedNamesHint.
  ///
  /// In en, this message translates to:
  /// **'Name to leave plain'**
  String get blockedNamesHint;

  /// No description provided for @blockedNamesAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get blockedNamesAdd;

  /// No description provided for @blockedNamesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No names yet. Type one above, or long-press an underlined name in an answer.'**
  String get blockedNamesEmpty;

  /// No description provided for @blockedNamesRemove.
  ///
  /// In en, this message translates to:
  /// **'Underline {name} again'**
  String blockedNamesRemove(String name);

  /// No description provided for @blockedNamesDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This name is already on the list.'**
  String get blockedNamesDuplicate;

  /// No description provided for @aiContextMeter.
  ///
  /// In en, this message translates to:
  /// **'Context {n} / {limit}'**
  String aiContextMeter(String n, String limit);

  /// No description provided for @aiContextNotice.
  ///
  /// In en, this message translates to:
  /// **'This conversation has exceeded the context warning threshold ({n} / {limit}). Longer context costs more per step and makes earlier content easier to miss. You can continue in a new conversation.'**
  String aiContextNotice(String n, String limit);

  /// No description provided for @aiContextWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Context warning threshold exceeded'**
  String get aiContextWarningTitle;

  /// No description provided for @aiContextWarningBody.
  ///
  /// In en, this message translates to:
  /// **'This conversation now has {n} of context (warning threshold {limit}). Longer context costs more per step and makes earlier content easier to miss. You can continue in a new conversation.'**
  String aiContextWarningBody(String n, String limit);

  /// No description provided for @aiContextNewChat.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get aiContextNewChat;

  /// No description provided for @aiContextStop.
  ///
  /// In en, this message translates to:
  /// **'Stop answering'**
  String get aiContextStop;

  /// No description provided for @aiContextDismiss.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get aiContextDismiss;

  /// No description provided for @aiWorkCompaction.
  ///
  /// In en, this message translates to:
  /// **'Compact context / ≈ {from} → {to} / {count} passages kept'**
  String aiWorkCompaction(String from, String to, int count);

  /// No description provided for @storyArtPackMissing.
  ///
  /// In en, this message translates to:
  /// **'No story art pack installed.'**
  String get storyArtPackMissing;

  /// No description provided for @portraitNotInPack.
  ///
  /// In en, this message translates to:
  /// **'This portrait is not in the pack.'**
  String get portraitNotInPack;

  /// No description provided for @portraitBlank.
  ///
  /// In en, this message translates to:
  /// **'The portrait for this line is blank.'**
  String get portraitBlank;

  /// No description provided for @storyArtPackTitle.
  ///
  /// In en, this message translates to:
  /// **'Story art'**
  String get storyArtPackTitle;

  /// No description provided for @storyArtPackOldIndex.
  ///
  /// In en, this message translates to:
  /// **'The installed knowledge base has no portrait data yet. Update it before downloading the story art pack.'**
  String get storyArtPackOldIndex;

  /// No description provided for @storyArtPackDescription.
  ///
  /// In en, this message translates to:
  /// **'Download size: {size}'**
  String storyArtPackDescription(String size);

  /// No description provided for @storyArtPackInstalled.
  ///
  /// In en, this message translates to:
  /// **'Portraits {count} / Scenes {scenes} / CG {cgs} / {size}'**
  String storyArtPackInstalled(int count, int scenes, int cgs, String size);

  /// No description provided for @storyArtPackUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'A new story art pack is available ({size}).'**
  String storyArtPackUpdateAvailable(String size);

  /// No description provided for @storyArtPackIncrementalUpdate.
  ///
  /// In en, this message translates to:
  /// **'A new story art pack is available (incremental {size}).'**
  String storyArtPackIncrementalUpdate(String size);

  /// No description provided for @storyArtVariantStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get storyArtVariantStandard;

  /// No description provided for @storyArtVariantHd.
  ///
  /// In en, this message translates to:
  /// **'HD'**
  String get storyArtVariantHd;

  /// No description provided for @storyArtVariantStandardSpec.
  ///
  /// In en, this message translates to:
  /// **'Portraits scaled to 800 pixels high, moderate quality, smaller.'**
  String get storyArtVariantStandardSpec;

  /// No description provided for @storyArtVariantHdSpec.
  ///
  /// In en, this message translates to:
  /// **'Portraits at their original size and every image at a higher quality, larger. Scenes and CGs are not large to begin with: mostly fewer compression marks.'**
  String get storyArtVariantHdSpec;

  /// No description provided for @storyArtVariantUnreleased.
  ///
  /// In en, this message translates to:
  /// **'This version has not been released yet.'**
  String get storyArtVariantUnreleased;

  /// No description provided for @storyArtChannelUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not read what is released; GitHub may be out of reach.'**
  String get storyArtChannelUnreachable;

  /// No description provided for @storyArtRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get storyArtRetry;

  /// No description provided for @kbCheckChannel.
  ///
  /// In en, this message translates to:
  /// **'Check for knowledge base updates'**
  String get kbCheckChannel;

  /// No description provided for @storyArtVariantDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get storyArtVariantDownload;

  /// No description provided for @storyArtInUse.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get storyArtInUse;

  /// No description provided for @storyArtUseThis.
  ///
  /// In en, this message translates to:
  /// **'Use this one'**
  String get storyArtUseThis;

  /// No description provided for @storyArtPackDownload.
  ///
  /// In en, this message translates to:
  /// **'Download story art pack'**
  String get storyArtPackDownload;

  /// No description provided for @storyArtPackUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get storyArtPackUpdate;

  /// No description provided for @storyArtPackDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get storyArtPackDelete;

  /// No description provided for @storyArtPackCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get storyArtPackCancel;

  /// No description provided for @storyArtCredit.
  ///
  /// In en, this message translates to:
  /// **'Images: Arkwaifu (CC BY-NC 4.0) / Hypergryph'**
  String get storyArtCredit;

  /// No description provided for @storyArtPackEndfield.
  ///
  /// In en, this message translates to:
  /// **'Endfield stories have no art data.'**
  String get storyArtPackEndfield;

  /// No description provided for @storyArtPackDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the downloaded story art pack? You can download it again later.'**
  String get storyArtPackDeleteConfirm;

  /// No description provided for @storyArtPackError.
  ///
  /// In en, this message translates to:
  /// **'The story art pack operation failed. Please retry.'**
  String get storyArtPackError;

  /// No description provided for @storyArtPackProgress.
  ///
  /// In en, this message translates to:
  /// **'{received} / {total} ({percent}%)'**
  String storyArtPackProgress(String received, String total, String percent);

  /// No description provided for @portraitEyebrow.
  ///
  /// In en, this message translates to:
  /// **'PORTRAIT'**
  String get portraitEyebrow;

  /// No description provided for @portraitLines.
  ///
  /// In en, this message translates to:
  /// **'{n} lines'**
  String portraitLines(int n);

  /// No description provided for @portraitStories.
  ///
  /// In en, this message translates to:
  /// **'{n} stories'**
  String portraitStories(int n);

  /// No description provided for @portraitSprites.
  ///
  /// In en, this message translates to:
  /// **'{n} variants'**
  String portraitSprites(int n);

  /// No description provided for @portraitFaceBody.
  ///
  /// In en, this message translates to:
  /// **'face {face} / outfit {body}'**
  String portraitFaceBody(int face, int body);

  /// No description provided for @portraitGroupSpeakers.
  ///
  /// In en, this message translates to:
  /// **'Who else uses this portrait?'**
  String get portraitGroupSpeakers;

  /// No description provided for @portraitStoriesWith.
  ///
  /// In en, this message translates to:
  /// **'Stories where “{name}” has this portrait'**
  String portraitStoriesWith(String name);

  /// No description provided for @portraitOperator.
  ///
  /// In en, this message translates to:
  /// **'Operator file'**
  String get portraitOperator;

  /// No description provided for @portraitNoSprite.
  ///
  /// In en, this message translates to:
  /// **'No portrait is shown for this line.'**
  String get portraitNoSprite;

  /// No description provided for @portraitTapSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Show portraits of “{name}”'**
  String portraitTapSpeaker(String name);

  /// No description provided for @portraitGroupPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Portrait speakers'**
  String get portraitGroupPageTitle;

  /// No description provided for @portraitPassingPortraits.
  ///
  /// In en, this message translates to:
  /// **'{n} more portraits used little'**
  String portraitPassingPortraits(int n);

  /// No description provided for @portraitPassingHint.
  ///
  /// In en, this message translates to:
  /// **'Too few lines; probably voices from off the stage'**
  String get portraitPassingHint;

  /// No description provided for @portraitPassingSpeakers.
  ///
  /// In en, this message translates to:
  /// **'{n} more who appear little, their main portrait elsewhere'**
  String portraitPassingSpeakers(int n);

  /// No description provided for @portraitSpeakerCount.
  ///
  /// In en, this message translates to:
  /// **'{n} speakers'**
  String portraitSpeakerCount(int n);

  /// No description provided for @portraitMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get portraitMore;

  /// No description provided for @portraitStoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Stories with {name}'**
  String portraitStoryTitle(String name);

  /// No description provided for @portraitNoStories.
  ///
  /// In en, this message translates to:
  /// **'No stories found.'**
  String get portraitNoStories;

  /// No description provided for @storyArtDescription.
  ///
  /// In en, this message translates to:
  /// **'Portraits, backgrounds, CGs and close-ups from stories.'**
  String get storyArtDescription;

  /// No description provided for @storyArtClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get storyArtClose;

  /// No description provided for @storyArtJump.
  ///
  /// In en, this message translates to:
  /// **'Return to this point in the story'**
  String get storyArtJump;

  /// No description provided for @storyArtScene.
  ///
  /// In en, this message translates to:
  /// **'Scene'**
  String get storyArtScene;

  /// No description provided for @storyArtTall.
  ///
  /// In en, this message translates to:
  /// **'Tall image, tap to see all'**
  String get storyArtTall;

  /// No description provided for @storyArtNoScene.
  ///
  /// In en, this message translates to:
  /// **'No scene has appeared yet'**
  String get storyArtNoScene;

  /// No description provided for @storyArtMissing.
  ///
  /// In en, this message translates to:
  /// **'Image not in the story art pack.'**
  String get storyArtMissing;

  /// No description provided for @storyArtSceneSemantic.
  ///
  /// In en, this message translates to:
  /// **'Scene {number} of {total}'**
  String storyArtSceneSemantic(int number, int total);

  /// No description provided for @storyArtCgSemantic.
  ///
  /// In en, this message translates to:
  /// **'CG {number} of {total}, {title}'**
  String storyArtCgSemantic(int number, int total, String title);

  /// No description provided for @portraitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'View portrait fullscreen'**
  String get portraitFullscreen;

  /// No description provided for @portraitTitle.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get portraitTitle;

  /// No description provided for @collectionArtTitle.
  ///
  /// In en, this message translates to:
  /// **'Story art'**
  String get collectionArtTitle;

  /// No description provided for @terraTimelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Terra timeline'**
  String get terraTimelineTitle;

  /// No description provided for @terraTimelineCount.
  ///
  /// In en, this message translates to:
  /// **'{count} events'**
  String terraTimelineCount(int count);

  /// No description provided for @terraTimelineNote.
  ///
  /// In en, this message translates to:
  /// **'From PRTS Wiki\'s Terra timeline (泰拉年表, CC BY-NC-SA 4.0). The wiki\'s editors infer the dates from the stories and may be off; the story text settles the details.'**
  String get terraTimelineNote;

  /// No description provided for @terraTimelineParallel.
  ///
  /// In en, this message translates to:
  /// **'Parallel world'**
  String get terraTimelineParallel;

  /// No description provided for @terraTimelineFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter events or sources'**
  String get terraTimelineFilterHint;

  /// No description provided for @settingsStoryArt.
  ///
  /// In en, this message translates to:
  /// **'Story art'**
  String get settingsStoryArt;

  /// No description provided for @settingsStoryArtFolded.
  ///
  /// In en, this message translates to:
  /// **'Folded'**
  String get settingsStoryArtFolded;

  /// No description provided for @settingsStoryArtOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get settingsStoryArtOpen;

  /// No description provided for @settingsStoryArtFoldedDesc.
  ///
  /// In en, this message translates to:
  /// **'The story art overview opens folded, so pictures do not spoil a story. A collection\'s art page and the reader always show them.'**
  String get settingsStoryArtFoldedDesc;

  /// No description provided for @settingsStoryArtOpenDesc.
  ///
  /// In en, this message translates to:
  /// **'The story art overview opens with everything shown. A collection\'s art page and the reader always show them.'**
  String get settingsStoryArtOpenDesc;

  /// No description provided for @settingsStoryArtNeedsPack.
  ///
  /// In en, this message translates to:
  /// **'Requires the story art pack'**
  String get settingsStoryArtNeedsPack;

  /// No description provided for @artGalleryPortraits.
  ///
  /// In en, this message translates to:
  /// **'Portraits'**
  String get artGalleryPortraits;

  /// No description provided for @artGalleryBackgrounds.
  ///
  /// In en, this message translates to:
  /// **'Backgrounds'**
  String get artGalleryBackgrounds;

  /// No description provided for @artGallerySearch.
  ///
  /// In en, this message translates to:
  /// **'Search people, pictures or collections'**
  String get artGallerySearch;

  /// No description provided for @artGallerySearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear the search'**
  String get artGallerySearchClear;

  /// No description provided for @kbUpdateFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Knowledge base update'**
  String get kbUpdateFoundTitle;

  /// No description provided for @kbUpdateFoundBody.
  ///
  /// In en, this message translates to:
  /// **'New content can be downloaded:'**
  String get kbUpdateFoundBody;

  /// No description provided for @kbUpdateFoundArknights.
  ///
  /// In en, this message translates to:
  /// **'Arknights knowledge base'**
  String get kbUpdateFoundArknights;

  /// No description provided for @kbUpdateFoundEndfield.
  ///
  /// In en, this message translates to:
  /// **'Endfield knowledge base'**
  String get kbUpdateFoundEndfield;

  /// No description provided for @kbUpdateFoundArt.
  ///
  /// In en, this message translates to:
  /// **'Story art pack ({size})'**
  String kbUpdateFoundArt(String size);

  /// No description provided for @kbUpdateFoundLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get kbUpdateFoundLater;

  /// No description provided for @kbUpdateFoundOpen.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get kbUpdateFoundOpen;

  /// No description provided for @artGalleryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching images'**
  String get artGalleryEmpty;

  /// No description provided for @artGalleryCounts.
  ///
  /// In en, this message translates to:
  /// **'{portraits} portrait sets · {backgrounds} backgrounds · {cgs} CGs'**
  String artGalleryCounts(int portraits, int backgrounds, int cgs);

  /// No description provided for @appBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit ArkLores'**
  String get appBackAgainToExit;

  /// No description provided for @portraitScopeStory.
  ///
  /// In en, this message translates to:
  /// **'In this story'**
  String get portraitScopeStory;

  /// No description provided for @portraitScopeCollection.
  ///
  /// In en, this message translates to:
  /// **'In this collection'**
  String get portraitScopeCollection;

  /// No description provided for @portraitScopeCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sets here'**
  String portraitScopeCount(int count);

  /// No description provided for @bookmarkAuthor.
  ///
  /// In en, this message translates to:
  /// **'Note by {name}'**
  String bookmarkAuthor(String name);

  /// No description provided for @excerptEmpty.
  ///
  /// In en, this message translates to:
  /// **'Long-press text to add a bookmark.'**
  String get excerptEmpty;

  /// No description provided for @bookmarksStoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks in this story. Long-press any line to add one.'**
  String get bookmarksStoryEmpty;

  /// No description provided for @bookmarksInStory.
  ///
  /// In en, this message translates to:
  /// **'Story bookmarks'**
  String get bookmarksInStory;

  /// No description provided for @bookmarksInStoryCount.
  ///
  /// In en, this message translates to:
  /// **'Story bookmarks ({count})'**
  String bookmarksInStoryCount(int count);

  /// No description provided for @bookmarkAdd.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get bookmarkAdd;

  /// No description provided for @bookmarkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get bookmarkRemove;

  /// No description provided for @bookmarkAdded.
  ///
  /// In en, this message translates to:
  /// **'Bookmarked'**
  String get bookmarkAdded;

  /// No description provided for @bookmarkRemoved.
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get bookmarkRemoved;

  /// No description provided for @bookmarkUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get bookmarkUndo;

  /// No description provided for @bookmarkAddNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get bookmarkAddNote;

  /// No description provided for @bookmarkEditNote.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get bookmarkEditNote;

  /// No description provided for @bookmarkNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Add a thought or lore note (optional)'**
  String get bookmarkNoteHint;

  /// No description provided for @bookmarkNoteSaved.
  ///
  /// In en, this message translates to:
  /// **'Note saved'**
  String get bookmarkNoteSaved;

  /// No description provided for @bookmarkCopyLine.
  ///
  /// In en, this message translates to:
  /// **'Copy line'**
  String get bookmarkCopyLine;

  /// No description provided for @bookmarkCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get bookmarkCopied;

  /// No description provided for @bookmarkFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get bookmarkFolders;

  /// No description provided for @bookmarkNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get bookmarkNewFolder;

  /// No description provided for @bookmarkFolderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get bookmarkFolderName;

  /// No description provided for @bookmarkRenameFolder.
  ///
  /// In en, this message translates to:
  /// **'Rename folder'**
  String get bookmarkRenameFolder;

  /// No description provided for @bookmarkNoFolderNeeded.
  ///
  /// In en, this message translates to:
  /// **'Leave unchecked to keep in All only'**
  String get bookmarkNoFolderNeeded;

  /// No description provided for @bookmarkSourceChanged.
  ///
  /// In en, this message translates to:
  /// **'The source changed. Showing your saved excerpt.'**
  String get bookmarkSourceChanged;

  /// No description provided for @bookmarkDeleteFolder.
  ///
  /// In en, this message translates to:
  /// **'Delete folder'**
  String get bookmarkDeleteFolder;

  /// No description provided for @bookmarkDeleteFolderConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this folder? All bookmarks will be kept.'**
  String get bookmarkDeleteFolderConfirm;

  /// No description provided for @bookmarkVoices.
  ///
  /// In en, this message translates to:
  /// **'Voice lines'**
  String get bookmarkVoices;

  /// No description provided for @bookmarkOtherStories.
  ///
  /// In en, this message translates to:
  /// **'Other stories'**
  String get bookmarkOtherStories;

  /// No description provided for @bookmarkOther.
  ///
  /// In en, this message translates to:
  /// **'Other sources'**
  String get bookmarkOther;

  /// No description provided for @bookmarkLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get bookmarkLoadMore;

  /// No description provided for @bookmarkSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search bookmarks, notes, or titles'**
  String get bookmarkSearchHint;

  /// No description provided for @bookmarkClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get bookmarkClearAll;

  /// No description provided for @bookmarkClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all {count} bookmarks?'**
  String bookmarkClearConfirm(int count);

  /// No description provided for @bookmarkExportMaterial.
  ///
  /// In en, this message translates to:
  /// **'Save to My Materials'**
  String get bookmarkExportMaterial;

  /// No description provided for @bookmarkExported.
  ///
  /// In en, this message translates to:
  /// **'Saved to My Materials'**
  String get bookmarkExported;

  /// No description provided for @bookmarkCount.
  ///
  /// In en, this message translates to:
  /// **'{count} bookmarks'**
  String bookmarkCount(int count);

  /// No description provided for @evidenceBoardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Evidence Boards'**
  String get evidenceBoardsTitle;

  /// No description provided for @evidenceBoardsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Spatial hex deduction boards, linked citations, and playable briefings'**
  String get evidenceBoardsSubtitle;

  /// No description provided for @evidenceBoardsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search boards, titles, or notes'**
  String get evidenceBoardsSearchHint;

  /// No description provided for @evidenceBoardsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No evidence boards yet. Start from a template, bookmarks, or an Ask answer.'**
  String get evidenceBoardsEmpty;

  /// No description provided for @evidenceBoardCreate.
  ///
  /// In en, this message translates to:
  /// **'New Board'**
  String get evidenceBoardCreate;

  /// No description provided for @evidenceBoardImport.
  ///
  /// In en, this message translates to:
  /// **'Import .arkboard.json'**
  String get evidenceBoardImport;

  /// No description provided for @evidenceBoardTemplates.
  ///
  /// In en, this message translates to:
  /// **'Starter Templates'**
  String get evidenceBoardTemplates;

  /// No description provided for @evidenceBoardMetricBoards.
  ///
  /// In en, this message translates to:
  /// **'Boards'**
  String get evidenceBoardMetricBoards;

  /// No description provided for @evidenceBoardMetricNodes.
  ///
  /// In en, this message translates to:
  /// **'Nodes'**
  String get evidenceBoardMetricNodes;

  /// No description provided for @evidenceBoardMetricConflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get evidenceBoardMetricConflicts;

  /// No description provided for @evidenceBoardMetricUnplaced.
  ///
  /// In en, this message translates to:
  /// **'Unplaced'**
  String get evidenceBoardMetricUnplaced;

  /// No description provided for @evidenceBoardNodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count} nodes'**
  String evidenceBoardNodeCount(int count);

  /// No description provided for @evidenceBoardEdgeCount.
  ///
  /// In en, this message translates to:
  /// **'{count} links'**
  String evidenceBoardEdgeCount(int count);

  /// No description provided for @evidenceBoardConflictCount.
  ///
  /// In en, this message translates to:
  /// **'{count} conflicts'**
  String evidenceBoardConflictCount(int count);

  /// No description provided for @evidenceBoardUnplacedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unplaced'**
  String evidenceBoardUnplacedCount(int count);

  /// No description provided for @evidenceBoardRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get evidenceBoardRename;

  /// No description provided for @evidenceBoardDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get evidenceBoardDuplicate;

  /// No description provided for @evidenceBoardExport.
  ///
  /// In en, this message translates to:
  /// **'Export / Share'**
  String get evidenceBoardExport;

  /// No description provided for @evidenceBoardDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get evidenceBoardDelete;

  /// No description provided for @evidenceBoardDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete board “{title}” and all its nodes and links?'**
  String evidenceBoardDeleteConfirm(String title);

  /// No description provided for @evidenceBoardImported.
  ///
  /// In en, this message translates to:
  /// **'Imported board “{title}”'**
  String evidenceBoardImported(String title);

  /// No description provided for @evidenceBoardImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {reason}'**
  String evidenceBoardImportFailed(String reason);

  /// No description provided for @evidenceBoardLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading evidence board'**
  String get evidenceBoardLoading;

  /// No description provided for @evidenceBoardLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get evidenceBoardLoadFailed;

  /// No description provided for @evidenceViewCanvas.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get evidenceViewCanvas;

  /// No description provided for @evidenceViewOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get evidenceViewOutline;

  /// No description provided for @evidenceViewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get evidenceViewTimeline;

  /// No description provided for @evidenceAddNode.
  ///
  /// In en, this message translates to:
  /// **'Add Node'**
  String get evidenceAddNode;

  /// No description provided for @evidenceUnplacedTray.
  ///
  /// In en, this message translates to:
  /// **'Unplaced Tray'**
  String get evidenceUnplacedTray;

  /// No description provided for @evidenceUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get evidenceUndo;

  /// No description provided for @evidenceRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get evidenceRedo;

  /// No description provided for @evidenceUndone.
  ///
  /// In en, this message translates to:
  /// **'Undid last change'**
  String get evidenceUndone;

  /// No description provided for @evidenceRedone.
  ///
  /// In en, this message translates to:
  /// **'Redid change'**
  String get evidenceRedone;

  /// No description provided for @evidenceFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter & Search'**
  String get evidenceFilter;

  /// No description provided for @evidenceTidy.
  ///
  /// In en, this message translates to:
  /// **'Hex Tidy'**
  String get evidenceTidy;

  /// No description provided for @evidencePlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get evidencePlay;

  /// No description provided for @evidenceRotate.
  ///
  /// In en, this message translates to:
  /// **'Toggle Landscape'**
  String get evidenceRotate;

  /// No description provided for @evidenceSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search titles, quotes, speakers, or refs'**
  String get evidenceSearchHint;

  /// No description provided for @evidenceLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get evidenceLink;

  /// No description provided for @evidenceLinkBanner.
  ///
  /// In en, this message translates to:
  /// **'Link mode: tap a target node or an empty hex to create and link'**
  String get evidenceLinkBanner;

  /// No description provided for @evidenceLinkCreated.
  ///
  /// In en, this message translates to:
  /// **'Link created'**
  String get evidenceLinkCreated;

  /// No description provided for @evidenceLinkReverse.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get evidenceLinkReverse;

  /// No description provided for @evidenceLinkConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm Link'**
  String get evidenceLinkConfirm;

  /// No description provided for @evidenceSpotlight.
  ///
  /// In en, this message translates to:
  /// **'Spotlight'**
  String get evidenceSpotlight;

  /// No description provided for @evidenceSpotlightActive.
  ///
  /// In en, this message translates to:
  /// **'Spotlight active · showing connected chain'**
  String get evidenceSpotlightActive;

  /// No description provided for @evidenceSpotlightExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get evidenceSpotlightExit;

  /// No description provided for @evidenceMultiSelect.
  ///
  /// In en, this message translates to:
  /// **'Multi-Select'**
  String get evidenceMultiSelect;

  /// No description provided for @evidenceSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String evidenceSelectedCount(int count);

  /// No description provided for @evidenceClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get evidenceClearSelection;

  /// No description provided for @evidenceOpenSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get evidenceOpenSource;

  /// No description provided for @evidenceAskAi.
  ///
  /// In en, this message translates to:
  /// **'Ask AI'**
  String get evidenceAskAi;

  /// No description provided for @evidenceEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get evidenceEdit;

  /// No description provided for @evidenceInspect.
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get evidenceInspect;

  /// No description provided for @evidenceMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get evidenceMore;

  /// No description provided for @evidenceCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get evidenceCancel;

  /// No description provided for @evidenceSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get evidenceSave;

  /// No description provided for @evidenceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get evidenceConfirm;

  /// No description provided for @evidenceBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get evidenceBack;

  /// No description provided for @evidenceKindQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get evidenceKindQuote;

  /// No description provided for @evidenceKindCharacter.
  ///
  /// In en, this message translates to:
  /// **'Character'**
  String get evidenceKindCharacter;

  /// No description provided for @evidenceKindCg.
  ///
  /// In en, this message translates to:
  /// **'CG / Scene'**
  String get evidenceKindCg;

  /// No description provided for @evidenceKindTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get evidenceKindTimeline;

  /// No description provided for @evidenceKindHypothesis.
  ///
  /// In en, this message translates to:
  /// **'Hypothesis'**
  String get evidenceKindHypothesis;

  /// No description provided for @evidenceKindConclusion.
  ///
  /// In en, this message translates to:
  /// **'Conclusion'**
  String get evidenceKindConclusion;

  /// No description provided for @evidenceEdgeSupports.
  ///
  /// In en, this message translates to:
  /// **'Supports'**
  String get evidenceEdgeSupports;

  /// No description provided for @evidenceEdgeTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get evidenceEdgeTimeline;

  /// No description provided for @evidenceEdgeContradicts.
  ///
  /// In en, this message translates to:
  /// **'Contradicts'**
  String get evidenceEdgeContradicts;

  /// No description provided for @evidenceEdgeIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get evidenceEdgeIdentity;

  /// No description provided for @evidenceEdgeHypothesis.
  ///
  /// In en, this message translates to:
  /// **'Provisional'**
  String get evidenceEdgeHypothesis;

  /// No description provided for @evidenceVerdictUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified'**
  String get evidenceVerdictUnverified;

  /// No description provided for @evidenceVerdictVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get evidenceVerdictVerified;

  /// No description provided for @evidenceVerdictDisputed.
  ///
  /// In en, this message translates to:
  /// **'Disputed'**
  String get evidenceVerdictDisputed;

  /// No description provided for @evidenceVerdictRefuted.
  ///
  /// In en, this message translates to:
  /// **'Refuted'**
  String get evidenceVerdictRefuted;

  /// No description provided for @evidenceActionAppear.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get evidenceActionAppear;

  /// No description provided for @evidenceActionFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get evidenceActionFocus;

  /// No description provided for @evidenceActionReveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get evidenceActionReveal;

  /// No description provided for @evidenceActionRefute.
  ///
  /// In en, this message translates to:
  /// **'Refute'**
  String get evidenceActionRefute;

  /// No description provided for @evidenceActionOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get evidenceActionOverview;

  /// No description provided for @evidenceFlowTopo.
  ///
  /// In en, this message translates to:
  /// **'Causal Topo'**
  String get evidenceFlowTopo;

  /// No description provided for @evidenceFlowTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get evidenceFlowTimeline;

  /// No description provided for @evidenceFlowCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get evidenceFlowCreated;

  /// No description provided for @evidenceTidyCausal.
  ///
  /// In en, this message translates to:
  /// **'Causal Flow'**
  String get evidenceTidyCausal;

  /// No description provided for @evidenceTidyChrono.
  ///
  /// In en, this message translates to:
  /// **'Chronological'**
  String get evidenceTidyChrono;

  /// No description provided for @evidenceTidyCluster.
  ///
  /// In en, this message translates to:
  /// **'Cluster Islands'**
  String get evidenceTidyCluster;

  /// No description provided for @evidenceSaveToMaterials.
  ///
  /// In en, this message translates to:
  /// **'Save to My Materials'**
  String get evidenceSaveToMaterials;

  /// No description provided for @evidenceSavedToMaterials.
  ///
  /// In en, this message translates to:
  /// **'Saved Markdown to My Materials'**
  String get evidenceSavedToMaterials;

  /// No description provided for @evidencePlaybackManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get evidencePlaybackManual;

  /// No description provided for @evidencePlaybackAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get evidencePlaybackAuto;

  /// No description provided for @evidencePlaybackClean.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get evidencePlaybackClean;

  /// No description provided for @evidencePlaybackPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous step'**
  String get evidencePlaybackPrev;

  /// No description provided for @evidencePlaybackNext.
  ///
  /// In en, this message translates to:
  /// **'Next step'**
  String get evidencePlaybackNext;

  /// No description provided for @evidencePlaybackPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get evidencePlaybackPause;

  /// No description provided for @evidencePlaybackResume.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get evidencePlaybackResume;

  /// No description provided for @evidencePlaybackExit.
  ///
  /// In en, this message translates to:
  /// **'Exit playback'**
  String get evidencePlaybackExit;

  /// No description provided for @evidencePlaybackFilmstrip.
  ///
  /// In en, this message translates to:
  /// **'Filmstrip'**
  String get evidencePlaybackFilmstrip;

  /// No description provided for @evidencePlaybackResetAuto.
  ///
  /// In en, this message translates to:
  /// **'Reset Auto-Flow'**
  String get evidencePlaybackResetAuto;

  /// No description provided for @evidencePlaybackAddStep.
  ///
  /// In en, this message translates to:
  /// **'Add Step'**
  String get evidencePlaybackAddStep;

  /// No description provided for @evidencePlaybackEditStep.
  ///
  /// In en, this message translates to:
  /// **'Edit Step'**
  String get evidencePlaybackEditStep;

  /// No description provided for @evidencePlaybackDeleteStep.
  ///
  /// In en, this message translates to:
  /// **'Delete Step'**
  String get evidencePlaybackDeleteStep;

  /// No description provided for @evidencePlaybackMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get evidencePlaybackMoveUp;

  /// No description provided for @evidencePlaybackMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get evidencePlaybackMoveDown;

  /// No description provided for @evidencePlaybackCleanHint.
  ///
  /// In en, this message translates to:
  /// **'Tap center to pause · Double-tap or Back to exit'**
  String get evidencePlaybackCleanHint;

  /// No description provided for @evidencePlaybackPausedInspect.
  ///
  /// In en, this message translates to:
  /// **'Paused · tap a card to inspect source'**
  String get evidencePlaybackPausedInspect;

  /// No description provided for @evidencePlaybackJumpSource.
  ///
  /// In en, this message translates to:
  /// **'Jump to Source'**
  String get evidencePlaybackJumpSource;

  /// No description provided for @evidencePlaybackNoSteps.
  ///
  /// In en, this message translates to:
  /// **'Add at least one placed node before playing'**
  String get evidencePlaybackNoSteps;

  /// No description provided for @evidencePlaybackDurationMs.
  ///
  /// In en, this message translates to:
  /// **'Duration (ms, 0 = auto)'**
  String get evidencePlaybackDurationMs;

  /// No description provided for @evidencePlaybackCaption.
  ///
  /// In en, this message translates to:
  /// **'Step caption'**
  String get evidencePlaybackCaption;

  /// No description provided for @evidencePlaybackTargetNodes.
  ///
  /// In en, this message translates to:
  /// **'Target nodes'**
  String get evidencePlaybackTargetNodes;

  /// No description provided for @evidencePlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get evidencePlaybackSpeed;

  /// No description provided for @evidenceEntrySummary.
  ///
  /// In en, this message translates to:
  /// **'{boards} boards · {nodes} nodes'**
  String evidenceEntrySummary(int boards, int nodes);

  /// No description provided for @evidenceEntryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Organize quotes, timelines, and theories on a hex canvas'**
  String get evidenceEntryEmpty;

  /// No description provided for @evidenceEntryOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get evidenceEntryOpen;

  /// No description provided for @evidencePinToBoard.
  ///
  /// In en, this message translates to:
  /// **'Pin to Evidence Board'**
  String get evidencePinToBoard;

  /// No description provided for @evidencePinnedToBoard.
  ///
  /// In en, this message translates to:
  /// **'Pinned to “{title}” Unplaced Tray'**
  String evidencePinnedToBoard(String title);

  /// No description provided for @evidencePinPickBoard.
  ///
  /// In en, this message translates to:
  /// **'Pin to Evidence Board'**
  String get evidencePinPickBoard;

  /// No description provided for @evidencePinNewBoard.
  ///
  /// In en, this message translates to:
  /// **'Create New Board & Pin'**
  String get evidencePinNewBoard;

  /// No description provided for @evidencePinGoToBoard.
  ///
  /// In en, this message translates to:
  /// **'Open Board'**
  String get evidencePinGoToBoard;

  /// No description provided for @evidenceGenerateFromBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Generate Evidence Board'**
  String get evidenceGenerateFromBookmarks;

  /// No description provided for @evidenceGeneratedFromBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Generated board from {count} bookmarks'**
  String evidenceGeneratedFromBookmarks(int count);

  /// No description provided for @evidenceAddToBoard.
  ///
  /// In en, this message translates to:
  /// **'Add to Board'**
  String get evidenceAddToBoard;

  /// No description provided for @evidenceConvertToBoard.
  ///
  /// In en, this message translates to:
  /// **'To Evidence Board'**
  String get evidenceConvertToBoard;

  /// No description provided for @evidenceConvertToBoardHint.
  ///
  /// In en, this message translates to:
  /// **'Convert this answer and its citations into a playable evidence board (0 tokens)'**
  String get evidenceConvertToBoardHint;

  /// No description provided for @evidencePasteBackToBoard.
  ///
  /// In en, this message translates to:
  /// **'Paste to Board'**
  String get evidencePasteBackToBoard;

  /// No description provided for @evidencePasteBackToBoardHint.
  ///
  /// In en, this message translates to:
  /// **'Append verified findings back to the source evidence board'**
  String get evidencePasteBackToBoardHint;

  /// No description provided for @evidencePastedBack.
  ///
  /// In en, this message translates to:
  /// **'Appended {count} findings to “{title}”'**
  String evidencePastedBack(int count, String title);

  /// No description provided for @evidenceCitedOnBoard.
  ///
  /// In en, this message translates to:
  /// **'Cited in {count} evidence board(s)'**
  String evidenceCitedOnBoard(int count);

  /// No description provided for @evidenceSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No jumpable source attached to this card'**
  String get evidenceSourceUnavailable;

  /// No description provided for @evidenceAiReturnBanner.
  ///
  /// In en, this message translates to:
  /// **'Verifying for board “{title}”'**
  String evidenceAiReturnBanner(String title);

  /// No description provided for @evidenceTemplateBlankTitle.
  ///
  /// In en, this message translates to:
  /// **'Blank Board'**
  String get evidenceTemplateBlankTitle;

  /// No description provided for @evidenceTemplateBlankDesc.
  ///
  /// In en, this message translates to:
  /// **'Start from a clean hex grid for freeform note-taking.'**
  String get evidenceTemplateBlankDesc;

  /// No description provided for @evidenceTemplateCorroborationTitle.
  ///
  /// In en, this message translates to:
  /// **'Multi-Source Corroboration'**
  String get evidenceTemplateCorroborationTitle;

  /// No description provided for @evidenceTemplateCorroborationDesc.
  ///
  /// In en, this message translates to:
  /// **'3 source cards converging on 1 conclusion for cross-checking.'**
  String get evidenceTemplateCorroborationDesc;

  /// No description provided for @evidenceTemplateTimelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeline Consistency Audit'**
  String get evidenceTemplateTimelineTitle;

  /// No description provided for @evidenceTemplateTimelineDesc.
  ///
  /// In en, this message translates to:
  /// **'Compare main and side chronologies to spot temporal inversions.'**
  String get evidenceTemplateTimelineDesc;

  /// No description provided for @evidenceTemplateIdentityTitle.
  ///
  /// In en, this message translates to:
  /// **'Character & Dossier Compare'**
  String get evidenceTemplateIdentityTitle;

  /// No description provided for @evidenceTemplateIdentityDesc.
  ///
  /// In en, this message translates to:
  /// **'Contrast two dossiers and citations to test a hypothesis.'**
  String get evidenceTemplateIdentityDesc;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
