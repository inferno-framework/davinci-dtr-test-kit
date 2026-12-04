require_relative '../../../tags'
require_relative '../dtr_full_ehr_abstract_adaptive_group'
require_relative '../resume/dtr_questionnaire_package_changedsince_test'
require_relative '../request/dtr_log_questionnaire_errors_request_validation_test'
require_relative 'resume_expired_saved_part_way_test'
require_relative 'expired_questionnaire_not_continued_test'
require_relative 'replacement_questionnaire_completed_test'
require_relative 'expired_questionnaire_attestation_test'
require_relative 'expired_questionnaire_reported_test'

module DaVinciDTRTestKit
  class DTRFullEHRV220WorkflowResumeExpired < DTRFullEHRV220AbstractAdaptive
    title 'Resume an Expired Questionnaire'
    id :dtr_full_ehr_v220_workflow_resume_expired
    description <<~DESCRIPTION
      During this group, the DTR client will demonstrate that when it resumes an in-progress
      QuestionnaireResponse whose Questionnaire has expired, it stops the in-progress
      QuestionnaireResponse, tells the user that the previously recorded content has expired, and
      completes the new version of the Questionnaire instead, using Inferno's Expiring Questionnaire.
      It is an adaptive Questionnaire with two versions of the same canonical URL, each with two
      required questions returned by $next-question one at a time. The tester will
      1. Retrieve version 1 of the Questionnaire, answer question 1 to get question 2, then save the
         in-progress QuestionnaireResponse without answering question 2, and close DTR.
      2. Relaunch DTR from the saved QuestionnaireResponse. When resuming, the client SHALL invoke
         the $questionnaire-package operation with the `changedsince` timestamp to see if the
         Questionnaire package has changed since it was last retrieved. Inferno will respond with
         version 1, with an `effectivePeriod` that ended between its first retrieval and this request,
         and version 2, which replaces it.
      3. Stop the expired QuestionnaireResponse, and complete and save version 2.

      Inferno checks the requests made, and the tester attests that the client told the user that
      the Questionnaire and its recorded content had expired and set the saved QuestionnaireResponse
      to `stopped`. Optionally, the client also reports the expired Questionnaire to the payer with
      `$log-questionnaire-errors`.
    DESCRIPTION
    run_as_group

    config(
      options: {
        dtr_workflow_tag: 'resume_expired',
        qp_response_template_fixture: File.join('resume_expired',
                                                'parameters_questionnaire_resume_expired_adaptive.json'),
        nq_questionnaire_template_fixture: File.join('resume_expired',
                                                     'resume_expired_adaptive_next_question_templates.json')
      }
    )

    interaction_group, = groups

    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_resume_expired_initial_interaction_wait
      title 'Retrieve, partially complete, and save the Questionnaire'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, retrieves version 1 of
        the Expiring Questionnaire, answers question 1, and saves the in-progress
        QuestionnaireResponse.
      )
      config(
        options: {
          dtr_sub_workflow_tag: RESUME_BEFORE_PAUSE_TAG,
          interaction_attestation: {
            instructions: <<~INSTRUCTIONS,
              Inferno will wait while the tester uses the DTR client to start Inferno's Expiring Questionnaire,
              retrieved from Inferno's simulated payer server. In this first step, do **not** complete
              the Questionnaire:
              - Launch DTR.
              - Answer question 1 and continue the form to get the second question.
              - Without answering question 2, save the draft response and close the DTR session.
            INSTRUCTIONS
            statement: 'question 1 was answered, the in-progress response was saved without an ' \
                       'answer to question 2, and the DTR session was closed.'
          }
        }
      )
    end

    interaction_group.test from: :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_resume_expired_relaunch_interaction_wait
      title 'Relaunch the expired Questionnaire and complete its replacement'
      description %(
        Inferno will act as a Payer DTR Server while the tester relaunches DTR from the saved
        QuestionnaireResponse. When the client asks for changes since the Questionnaire was retrieved
        (`changedsince`), Inferno returns the saved version of the Questionnaire as expired, along with
        a new version that replaces it, and the tester completes the new version. If the tester attested
        that the previous step was not completed, there is nothing to resume, so this test is skipped.
      )
      config(
        options: {
          dtr_sub_workflow_tag: RESUME_AFTER_PAUSE_TAG,
          skip_if_attested_false: :dtr_full_ehr_v220_resume_expired_initial_interaction_wait,
          qp_changedsince_response_template_fixture:
            File.join('resume_expired', 'parameters_questionnaire_resume_expired_changedsince.json'),
          interaction_attestation: {
            instructions: <<~INSTRUCTIONS,
              Inferno will wait while the tester uses the DTR client to resume the in-progress
              QuestionnaireResponse saved during the previous test, whose Questionnaire has since expired:
              - Relaunch DTR from the saved QuestionnaireResponse.
              - The DTR client should tell you that the saved Questionnaire has expired and that the
                answers recorded for it have expired. Do not continue the saved response.
              - Complete the new version of the Questionnaire: answer its question 1 and continue the
                form to get question 2, then answer question 2 and continue the form to complete it.
              - Save the completed form.
            INSTRUCTIONS
            statement: 'DTR was relaunched from the saved QuestionnaireResponse, the saved response was ' \
                       'not continued, and the new version of the Questionnaire was completed and saved ' \
                       'to the EHR.'
          }
        }
      )
    end

    # The relaunch wait goes right after the first wait, so the verification tests follow both.
    interaction_group.reorder :dtr_full_ehr_v220_resume_expired_relaunch_interaction_wait, 1
    # The expired version is not expected to be completed; the Expired Questionnaire group checks
    # that its replacement was.
    interaction_group.remove :dtr_full_ehr_v220_adaptive_questionnaires_completed

    group do
      id :dtr_full_ehr_v220_resume_expired
      title 'Expired Questionnaire'

      test from: :dtr_full_ehr_v220_resume_expired_saved_part_way
      test from: :dtr_full_ehr_v220_qp_changedsince
      test from: :dtr_full_ehr_v220_expired_questionnaire_not_continued
      test from: :dtr_full_ehr_v220_replacement_questionnaire_completed
      test from: :dtr_full_ehr_v220_expired_questionnaire_attestation
    end

    group do
      id :dtr_full_ehr_v220_resume_expired_log_errors
      title '$log-questionnaire-errors'
      optional

      test from: :dtr_full_ehr_v220_expired_questionnaire_reported
      test from: :dtr_full_ehr_v220_log_errors_request_validation do
        optional
        description %(
          The DTR client
          [SHALL support](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html#ci-c-oper-1)
          the [`$log-questionnaire-errors`](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html)
          operation, which this scenario's previous test expects the client to use to report the expired
          Questionnaire.

          During this test, Inferno verifies that each `$log-questionnaire-errors` request was sent to
          Inferno's `$log-questionnaire-errors` endpoint with a Parameters resource that conforms to the
          [DTR Log Questionnaire Errors Input Parameters](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-dtr-log-errors-input-parameters.html)
          profile, which requires a `questionnaire` canonical and an `operationOutcome` resource, and
          that the canonical identifies a Questionnaire Inferno returned during the interaction. The
          canonical
          [SHOULD be version-specific](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html#ci-c-oper-3),
          so a canonical without a version produces a warning rather than a failure. The test is skipped
          if the client sent no `$log-questionnaire-errors` request.
        )
        verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@oper-1',
                              'hl7.fhir.us.davinci-dtr_2.2.0@oper-3'
      end
    end
  end
end
