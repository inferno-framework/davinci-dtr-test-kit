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
  # Added by the two request waits of the Resume a Questionnaire and Resume an Expired Questionnaire
  # groups (dtr_sub_workflow_tag).
  RESUME_BEFORE_PAUSE_TAG = 'resume_before_pause'.freeze
  RESUME_AFTER_PAUSE_TAG = 'resume_after_pause'.freeze
  # Added by the Resume an Expired Questionnaire group's save step, to find requests made before
  # the resume step (dtr_sub_workflow_tag).
  RESUME_DURING_PAUSE_TAG = 'resume_during_pause'.freeze
end
