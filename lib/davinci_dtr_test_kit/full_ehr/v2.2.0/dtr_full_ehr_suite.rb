require 'udap_security_test_kit'
require 'smart_app_launch_test_kit'
require_relative '../v2.0.1/dtr_payer_registration_group'
require_relative '../../cross_suite/cors'
require_relative '../endpoints/mock_udap_smart_server/token_endpoint'
require_relative 'full_ehr_questionnaire_package_endpoint'
require_relative 'full_ehr_next_question_endpoint'
require_relative 'full_ehr_value_set_expand_endpoint'
require_relative 'full_ehr_log_questionnaire_errors_endpoint'
require_relative '../dtr_full_ehr_options'
require_relative 'cql_error/dtr_full_ehr_workflow_cql_error_group'
require_relative 'cql_prepopulation_error/dtr_full_ehr_workflow_cql_prepopulation_error_group'
require_relative 'no_steady_state/dtr_full_ehr_workflow_no_steady_state_group'
require_relative 'must_support/dtr_additional_questionnaires_interaction_group'
require_relative 'must_support/dtr_questionnaire_base_must_support_test'
require_relative 'must_support/dtr_questionnaire_adaptive_must_support_test'
require_relative 'must_support/dtr_questionnaire_standard_must_support_test'
require_relative 'must_support/dtr_questionnaire_response_base_must_support_test'
require_relative 'must_support/dtr_questionnaire_response_adaptive_must_support_test'
require_relative 'resume/dtr_full_ehr_workflow_resume_group'
require_relative 'workflows/dtr_full_ehr_workflow_adaptive_group'
require_relative 'standard/dtr_full_ehr_workflow_standard_group'
require_relative 'answer_origin/dtr_full_ehr_workflow_answer_origin_group'
require_relative 'coverage_information/dtr_full_ehr_workflow_coverage_information_group'

module DaVinciDTRTestKit
  class DTRFullEHRSuiteV220 < Inferno::TestSuite
    extend CORS

    id :dtr_full_ehr_v220
    title 'Da Vinci DTR Client Test Suite v2.2.0'
    description File.read(File.join(__dir__, 'dtr_full_ehr_suite_description_v220.md'))

    links [
      {
        label: 'Report Issue',
        url: 'https://github.com/inferno-framework/davinci-dtr-test-kit/issues'
      },
      {
        label: 'Open Source',
        url: 'https://github.com/inferno-framework/davinci-dtr-test-kit'
      },
      {
        label: 'Download',
        url: 'https://github.com/inferno-framework/davinci-dtr-test-kit/releases'
      },
      {
        label: 'Implementation Guide',
        url: 'https://hl7.org/fhir/us/davinci-dtr/2.2.0/'
      }
    ]

    requirement_sets(
      {
        identifier: 'hl7.fhir.us.davinci-dtr_2.2.0',
        title: 'Da Vinci Documentation Templates and Rules (DTR) v2.2.0',
        actor: 'DTR Client'
      }
    )

    suite_option :client_type,
                 title: 'Client Security Type',
                 list_options: [
                   {
                     label: 'SMART Backend Services',
                     value: DTRFullEHROptions::SMART_BACKEND_SERVICES_CONFIDENTIAL_ASYMMETRIC
                   },
                   {
                     label: 'UDAP B2B Client Credentials',
                     value: DTRFullEHROptions::UDAP_CLIENT_CREDENTIALS
                   }
                 ]

    # Hl7 Validator Wrapper:
    fhir_resource_validator do
      igs('hl7.fhir.us.davinci-dtr#2.2.0')

      exclude_message do |message|
        message.message.match?(/\A\S+: \S+: URL value '.*' does not resolve/)
      end
    end

    # Hl7 Validator Wrapper:
    fhir_resource_validator :no_unknown_extensions do
      igs('hl7.fhir.us.davinci-dtr#2.2.0')

      cli_context do
        extensions []
      end

      exclude_message do |message|
        message.message.match?(/\A\S+: \S+: URL value '.*' does not resolve/)
      end
    end

    allow_cors QUESTIONNAIRE_PACKAGE_PATH, NEXT_PATH, VALUE_SET_EXPAND_PATH, LOG_QUESTIONNAIRE_ERRORS_PATH

    route(:get, UDAPSecurityTestKit::UDAP_DISCOVERY_PATH, lambda { |_env|
      UDAPSecurityTestKit::MockUDAPServer.udap_server_metadata(id)
    })
    route(:get, SMARTAppLaunch::SMART_DISCOVERY_PATH, lambda { |_env|
      SMARTAppLaunch::MockSMARTServer.smart_server_metadata(id)
    })

    suite_endpoint :post, UDAPSecurityTestKit::REGISTRATION_PATH,
                   UDAPSecurityTestKit::MockUDAPServer::RegistrationEndpoint
    suite_endpoint :post, UDAPSecurityTestKit::TOKEN_PATH, MockUdapSmartServer::TokenEndpoint

    suite_endpoint :post, QUESTIONNAIRE_PACKAGE_PATH, MockPayer::FullEHRV220QuestionnairePackageEndpoint
    suite_endpoint :post, NEXT_PATH, MockPayer::FullEHRV220NextQuestionEndpoint
    suite_endpoint :get, VALUE_SET_EXPAND_PATH, MockPayer::FullEHRV220ValueSetExpandEndpoint
    suite_endpoint :post, VALUE_SET_EXPAND_PATH, MockPayer::FullEHRV220ValueSetExpandEndpoint
    suite_endpoint :post, LOG_QUESTIONNAIRE_ERRORS_PATH, MockPayer::FullEHRV220LogQuestionnaireErrorsEndpoint

    resume_test_route :get, RESUME_PASS_PATH do |request|
      request.query_parameters['token']
    end

    resume_test_route :get, RESUME_FAIL_PATH, result: 'fail' do |request|
      request.query_parameters['token']
    end

    group from: :dtr_client_payer_registration
    group do
      id :dtr_full_ehr_v220_questionnaire_workflows
      title 'Questionnaire Scenarios'

      group from: :dtr_full_ehr_v220_workflow_standard
      group from: :dtr_full_ehr_v220_workflow_adaptive
      group from: :dtr_full_ehr_v220_workflow_answer_origin
      group from: :dtr_full_ehr_v220_workflow_resume
      group from: :dtr_full_ehr_v220_workflow_coverage_information
    end

    group do
      id :dtr_full_ehr_v220_coverage
      title 'Cross-Questionnaire Requirements'

      group from: :dtr_full_ehr_v220_additional_qustionnaires_for_ms

      group do
        id :dtr_full_ehr_v220_questionnaire_must_support
        title 'Questionnaire Must Support'
        run_as_group

        test from: :dtr_full_ehr_v220_questionnaire_base_must_support
        test from: :dtr_full_ehr_v220_questionnaire_adaptive_must_support
        test from: :dtr_full_ehr_v220_questionnaire_standard_must_support
      end

      group do
        id :dtr_full_ehr_v220_questionnaire_response_must_support
        title 'QuestionnaireResponse Must Support'
        run_as_group

        test from: :dtr_full_ehr_v220_questionnaire_response_base_must_support
        test from: :dtr_full_ehr_v220_questionnaire_response_adaptive_must_support
      end
    end

    group do
      id :dtr_full_ehr_v220_error_handling
      title 'Error Handling'
      description %(
        These groups check how the DTR client handles problems with the Questionnaires it
        retrieves. The Questionnaires here are designed to trigger errors, so they are not
        counted toward Must Support coverage.
      )

      group from: :dtr_full_ehr_v220_workflow_cql_error
      group from: :dtr_full_ehr_v220_workflow_cql_prepopulation_error
      group from: :dtr_full_ehr_v220_workflow_no_steady_state
    end

    group from: :dtr_client_payer_auth_smart,
          required_suite_options: {
            client_type: DTRFullEHROptions::SMART_BACKEND_SERVICES_CONFIDENTIAL_ASYMMETRIC
          }
    group from: :dtr_client_payer_auth_udap,
          required_suite_options: {
            client_type: DTRFullEHROptions::UDAP_CLIENT_CREDENTIALS
          }
  end
end
