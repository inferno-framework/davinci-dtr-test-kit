require_relative '../dtr_full_ehr_abstract_error_scenario_group'
require_relative 'dtr_next_question_stopped_after_cql_error_test'

module DaVinciDTRTestKit
  # Scenario for ID-194: Inferno returns a two-stage adaptive Questionnaire. The first
  # $next-question response asks for one manually entered answer; the second adds a required item
  # whose non-pre-population logic is malformed CQL. The client is expected to stop asking for
  # questions, log the error, and stop the user. The shared error scenario setup (no rendering
  # attestation or completion check, no Must Support coverage, and the $log-questionnaire-errors
  # group) comes from DTRFullEHRV220AbstractErrorScenario.
  class DTRFullEHRV220WorkflowCQLError < DTRFullEHRV220AbstractErrorScenario
    title 'CQL Error Handling'
    id :dtr_full_ehr_v220_workflow_cql_error
    description <<~DESCRIPTION
      During this group, the DTR client will demonstrate that it recognizes problematic CQL in
      Questionnaire logic that is not used for pre-population, stops requesting further questions,
      reports the error to the payer using the `$log-questionnaire-errors` operation, and prohibits
      the user from completing the form.

      Inferno returns its CQL Error Questionnaire, a two-stage adaptive Questionnaire. The first
      `$next-question` response asks for a single manually entered answer. Once it is answered, the
      next `$next-question` response adds a required, read-only item whose `calculatedExpression`
      extension contains malformed CQL. Because the error is in questionnaire logic that will prevent
      the user from completing the Questionnaire, the client is expected to stop rather than continue
      with manual entry (see
      [spec-76](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-76) through
      [spec-81](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-81)).
      Inferno checks that the `$questionnaire-package` and `$next-question` exchanges are
      conformant, that no `$next-question` request follows the response containing the error, and
      that the `$log-questionnaire-errors` request is conformant. The tester attests that the user
      was notified and stopped, and separately that no PHI was logged. The Questionnaire is not
      counted toward Must Support coverage because it is never completed.
    DESCRIPTION
    run_as_group

    config(
      options: {
        dtr_workflow_tag: 'cql_error',
        cql_error_item_link_id: DTRFullEHRV220NextQuestionStoppedAfterCQLErrorTest::CQL_ERROR_ITEM_LINK_ID,
        qp_response_template_fixture: File.join('cql_error', 'parameters_questionnaire_cql_error.json'),
        nq_questionnaire_template_fixture: File.join('cql_error', 'cql_error_next_question_template.json'),
        interaction_attestation: {
          instructions: <<~INSTRUCTIONS,
            Inferno will wait while the tester uses the DTR client to begin completion of Inferno's CQL Error
            Questionnaire. The Questionnaire is not expected to be completed but testers must:
            - Launch DTR, complete the first question, and continue the form.
            - Be prevented from completing the form by the DTR client which will warn them of an error
              in the CQL-based calculation logic on the second question.
          INSTRUCTIONS
          statement: 'the DTR client notified the user of an issue with the Questionnaire and ' \
                     'prevented further completion of the form.'
        }
      }
    )

    interaction_group, _package_group, next_question_group = groups

    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_cql_error_interaction_wait
      title 'Retrieve the Questionnaire and stop at the CQL error'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, retrieves the CQL
        Error Questionnaire, and answers its first question, after which the client is expected
        to stop the user because the next `$next-question` response contains malformed CQL. To
        continue, the tester attests whether the user was notified and prohibited from completing
        the form. Attesting false fails this test, and the remaining tests are still evaluated.
      )
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-81'
    end

    next_question_group.test from: :dtr_full_ehr_v220_nq_stopped_after_cql_error
  end
end
