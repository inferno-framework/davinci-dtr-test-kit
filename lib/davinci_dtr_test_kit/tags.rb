module DaVinciDTRTestKit
  QUESTIONNAIRE_TAG = 'payer_server_questionnaire_package'.freeze
  NEXT_TAG = 'payer_server_adaptive_questionnaire_package'.freeze
  VALUE_SET_EXPAND_TAG = 'payer_server_value_set_expand'.freeze
  QUESTIONNAIRE_PACKAGE_TAG = 'dtr_questionnaire_package'.freeze
  CLIENT_NEXT_TAG = 'dtr_questionnaire_next_question'.freeze
  CLIENT_VALUE_SET_EXPAND_TAG = 'dtr_value_set_expand'.freeze
  CLIENT_LOG_QUESTIONNAIRE_ERRORS_TAG = 'dtr_log_questionnaire_errors'.freeze
  CLIENT_QUESTIONNAIRE_MUST_SUPPORT = 'dtr_questionnaire_must_support'.freeze
  EHR_AUTHORIZE_TAG = 'dtr_smart_app_ehr_authorize'.freeze
  SUPPORTED_PAYER_TAG = 'light_ehr_supported_payer_endpoint'.freeze
  # Added to the requests of each of the two waits in the Resume a Questionnaire and Resume an Expired
  # Questionnaire groups (dtr_sub_workflow_tag), by the simulated payer's $questionnaire-package,
  # $next-question and $log-questionnaire-errors endpoints.
  RESUME_BEFORE_PAUSE_TAG = 'resume_before_pause'.freeze
  RESUME_AFTER_PAUSE_TAG = 'resume_after_pause'.freeze
end
