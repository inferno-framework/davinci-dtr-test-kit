require_relative '../dtr_full_ehr_abstract_adaptive_group'
require_relative 'cql_prepopulation_error_manual_answer_test'
require_relative '../cql_error/log_questionnaire_errors_no_phi_attestation_test'
require_relative '../request/dtr_log_questionnaire_errors_request_validation_test'

module DaVinciDTRTestKit
  class DTRFullEHRV220WorkflowCQLPrepopulationError < DTRFullEHRV220AbstractAdaptive
    title 'CQL Pre-population Error Handling'
    id :dtr_full_ehr_v220_workflow_cql_prepopulation_error
    description <<~DESCRIPTION
      During this group, the DTR client will demonstrate that it recognizes problematic CQL that is only
      used to pre-populate answers, reports the error to the payer using the `$log-questionnaire-errors`
      operation, warns the user that pre-population failed, and allows the user to continue and complete
      the form.

      Inferno returns its CQL Pre-population Error Questionnaire, an adaptive Questionnaire with one
      required question, **Patient Last Name**, whose `initialExpression` extension contains malformed
      CQL. Because the CQL is only used for pre-population, the client is expected to let the user answer
      the question manually (see
      [spec-76](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-76) through
      [spec-79](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-79)).
      Inferno checks that the `$questionnaire-package` and `$next-question` exchanges are conformant,
      that the Questionnaire was completed with a manually entered answer to Patient Last Name, and that
      the `$log-questionnaire-errors` request is conformant. The tester attests that the user was warned
      that pre-population failed, and separately that no PHI was logged. The Questionnaire and the
      QuestionnaireResponses sent with it are not counted toward Must Support coverage because the
      Questionnaire is designed to trigger an error.
    DESCRIPTION
    run_as_group

    config(
      options: {
        qp_single_use: true,
        dtr_workflow_tag: 'cql_prepopulation_error',
        dtr_exclude_from_questionnaire_must_support: true,
        cql_error_item_link_id: DTRFullEHRV220CQLPrepopulationErrorManualAnswerTest::PREPOPULATION_ERROR_LINK_ID,
        qp_response_template_fixture: File.join('cql_prepopulation_error',
                                                'parameters_questionnaire_cql_prepopulation_error.json'),
        nq_questionnaire_template_fixture: File.join('cql_prepopulation_error',
                                                     'cql_prepopulation_error_next_question_template.json'),
        interaction_attestation: {
          instructions: <<~INSTRUCTIONS,
            Inferno will wait while the tester uses the DTR client to complete
            Inferno's CQL Pre-population Error Questionnaire. Testers must:
            - Launch DTR and retrieve the Questionnaire.
            - Be warned by the DTR client that the **Patient Last Name** question could not be pre-populated
              because of an error in its CQL.
            - Type in an answer to Patient Last Name and complete the form.
          INSTRUCTIONS
          statement: 'the DTR client warned the user that pre-population failed for the Patient Last Name ' \
                     'question, and the user was able to answer it manually and complete the form.'
        }
      }
    )

    interaction_group, _package_group, _next_question_group = groups

    interaction_group.remove :dtr_full_ehr_v220_ui_display_and_interaction
    interaction_group.remove :dtr_full_ehr_v220_adaptive_questionnaires_completed
    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_cql_prepopulation_error_interaction_wait
      title 'Complete the Questionnaire after pre-population fails'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, retrieves the CQL
        Pre-population Error Questionnaire, and completes it. The client is expected to warn the user that
        the Patient Last Name question could not be pre-populated and let the user answer it manually. To
        continue, the tester attests whether the user was warned and able to complete the form. Attesting
        false fails this test, and the remaining tests are still evaluated.
      )
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-79'
    end
    interaction_group.test from: :dtr_full_ehr_v220_cql_prepopulation_error_manual_answer

    group do
      title '$log-questionnaire-errors'

      test from: :dtr_full_ehr_v220_log_errors_request_validation
      test from: :dtr_full_ehr_v220_log_errors_no_phi_attestation
    end
  end
end
