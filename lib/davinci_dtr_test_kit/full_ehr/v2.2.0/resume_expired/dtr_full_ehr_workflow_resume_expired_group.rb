require_relative '../../../tags'
require_relative '../dtr_full_ehr_abstract_standard_group'
require_relative 'expiring_questionnaire_retrieved_test'
require_relative 'expired_questionnaire_retrieved_test'

module DaVinciDTRTestKit
  class DTRFullEHRV220WorkflowResumeExpired < DTRFullEHRV220AbstractStandard
    title 'Resume an Expired Questionnaire'
    id :dtr_full_ehr_v220_workflow_resume_expired
    description <<~DESCRIPTION
      During this group, the DTR client will demonstrate that when it resumes a saved, in-progress
      QuestionnaireResponse whose Questionnaire has expired, it stops the QuestionnaireResponse and
      tells the user that the previously recorded content has expired, using Inferno's Expiring
      Questionnaire, a standard Questionnaire with two required questions. Its canonical url is new
      each time this group is run, so that an earlier run's expired Questionnaire doesn't affect it.
      The tester will
      1. Launch DTR, which requests the Questionnaire package. Inferno returns the Expiring
         Questionnaire and continues as soon as it has.
      2. Answer question 1, save the in-progress QuestionnaireResponse without answering question 2,
         and close DTR.
      3. Relaunch DTR from the saved QuestionnaireResponse, which requests the current state of the
         Questionnaire. Inferno expires the Questionnaire when this step starts, returns it with an
         `effectivePeriod` ending at that time, and continues as soon as it has.
      4. Check that the client stopped the saved QuestionnaireResponse and told the user that its
         content has expired.

      Once Inferno has expired the Questionnaire, it returns it, with no new version to replace it, to
      any $questionnaire-package request, unless the request's `changedsince` is later than the expiry.
      This diverges from the IG's recommendation: an expired Questionnaire retrieved without asking
      for it by its versioned canonical is something the client
      [SHOULD report as an error](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-124)
      to the payer. Inferno doesn't require clients to ask for the Questionnaire by canonical and
      doesn't check for the error report.

      The IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-123)
      clients to act on an `effectivePeriod` that ends prior to the current date. Inferno's ends
      minutes before the client resumes, on the same day, so the client needs to compare the time
      and not only the date.
    DESCRIPTION
    run_as_group

    config(
      options: {
        dtr_workflow_tag: 'resume_expired',
        # Inferno sets effectivePeriod only to expire the Questionnaire, so the scenario's
        # Questionnaires don't count toward the Questionnaire must support tests.
        dtr_exclude_from_questionnaire_must_support: true,
        qp_response_template_fixture: File.join('resume_expired',
                                                'parameters_questionnaire_resume_expired_static.json')
      }
    )

    STOP_WAITING_LINK = <<~LINK.freeze
      If the DTR client can't retrieve the Questionnaire, [click here](%<stop_waiting_url>s) to stop waiting.
    LINK

    # The save and resume steps need the Expiring Questionnaire, unexpired, from the first step.
    RETURNED_BEFORE_EXPIRY = { wait: :dtr_full_ehr_v220_resume_expired_retrieve_wait, expired: false }.freeze

    interaction_group, = groups

    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_resume_expired_retrieve_wait
      title 'Retrieve the Questionnaire'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, and continues as soon as it
        has returned the Expiring Questionnaire.
      )
      config(
        options: {
          dtr_sub_workflow_tag: RESUME_BEFORE_PAUSE_TAG,
          qp_continue_on_request: true,
          interaction_message: <<~MESSAGE
            Inferno will wait while the tester uses the DTR client to retrieve Inferno's Expiring
            Questionnaire from Inferno's simulated payer server:
            - Launch DTR.

            Inferno continues as soon as it has returned the Questionnaire.

            #{STOP_WAITING_LINK}
          MESSAGE
        }
      )
    end

    interaction_group.test from: :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_resume_expired_save_wait
      title 'Partially complete and save the Questionnaire'
      description %(
        The tester answers question 1 of the Expiring Questionnaire, saves the in-progress
        QuestionnaireResponse, and closes DTR. If the tester stopped waiting in the previous step, or
        Inferno did not return the Expiring Questionnaire during it, this test is skipped.
      )
      config(
        options: {
          # Requests made here come too early: the Questionnaire expires only in the next step.
          dtr_sub_workflow_tag: RESUME_DURING_PAUSE_TAG,
          skip_if_attested_false: :dtr_full_ehr_v220_resume_expired_retrieve_wait,
          skip_unless_questionnaire_returned: RETURNED_BEFORE_EXPIRY,
          hide_endpoint_details: true,
          interaction_attestation: {
            instructions: <<~INSTRUCTIONS,
              In the DTR client, do **not** complete the Expiring Questionnaire:
              - Answer question 1.
              - Without answering question 2, save the draft response and close the DTR session.

              Don't relaunch DTR yet: you'll resume the saved response in the next step, after Inferno
              has expired the Questionnaire.
            INSTRUCTIONS
            statement: 'question 1 was answered, the in-progress response was saved without an ' \
                       'answer to question 2, and the DTR session was closed.'
          }
        }
      )
    end

    interaction_group.test from: :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_resume_expired_resume_wait
      title 'Relaunch DTR from the saved QuestionnaireResponse'
      description %(
        Inferno expires the Expiring Questionnaire when this test starts, then acts as a Payer DTR
        Server while the tester relaunches DTR from the saved QuestionnaireResponse, and continues as
        soon as it has returned the expired Questionnaire. If the tester attested that the previous
        step was not completed, or Inferno did not return the Expiring Questionnaire when DTR was first
        launched, there is nothing to resume, so this test is skipped.
      )
      config(
        options: {
          dtr_sub_workflow_tag: RESUME_AFTER_PAUSE_TAG,
          skip_if_attested_false: :dtr_full_ehr_v220_resume_expired_save_wait,
          skip_unless_questionnaire_returned: RETURNED_BEFORE_EXPIRY,
          qp_continue_on_request: true,
          qp_expire_questionnaires: true,
          interaction_message: <<~MESSAGE
            Inferno will wait while the tester uses the DTR client to resume the in-progress
            QuestionnaireResponse saved during the previous test:
            - Relaunch DTR from the saved QuestionnaireResponse.

            Inferno continues as soon as it has returned the Questionnaire.

            #{STOP_WAITING_LINK}
          MESSAGE
        }
      )
    end

    interaction_group.test from: :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_resume_expired_stopped_wait
      title 'Saved QuestionnaireResponse stopped'
      description %(
        The tester confirms that the DTR client recognized that the Questionnaire had expired, stopped
        the saved QuestionnaireResponse, and told the user that its recorded content has expired. If
        the tester stopped waiting in the previous step, or Inferno did not return the expired
        Questionnaire during it, this test is skipped. Inferno's simulated payer server keeps
        responding during this test, so the client can still make requests, such as
        $log-questionnaire-errors.
      )
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-123'
      config(
        options: {
          skip_if_attested_false: :dtr_full_ehr_v220_resume_expired_resume_wait,
          skip_unless_questionnaire_returned: { wait: :dtr_full_ehr_v220_resume_expired_resume_wait, expired: true },
          # Requests made while the tester checks the saved response still get the Questionnaire
          # expired as of the same time.
          qp_expire_questionnaires: :keep,
          interaction_attestation: {
            instructions: <<~INSTRUCTIONS,
              In the DTR client, check the saved QuestionnaireResponse:
              - Check that the DTR client tells you that the Questionnaire and its recorded answers have
                expired.
              - Check that the saved response can no longer be continued (for example, the client
                shows it as stopped or won't reopen it for editing).

              Inferno's simulated payer server keeps responding while you do this, for example to
              `$log-questionnaire-errors`.
            INSTRUCTIONS
            statement: 'the DTR client told the user that the Questionnaire and its recorded content had ' \
                       'expired, and the saved QuestionnaireResponse can no longer be continued.'
          }
        }
      )
    end

    # The verification tests follow the four steps. Inferno does not ask the tester to complete the
    # expired Questionnaire, so the general display and interaction attestation does not apply.
    interaction_group.remove :dtr_full_ehr_v220_ui_display_and_interaction

    group do
      id :dtr_full_ehr_v220_resume_expired
      title 'Expired Questionnaire'

      test from: :dtr_full_ehr_v220_expiring_questionnaire_retrieved
      test from: :dtr_full_ehr_v220_expired_questionnaire_retrieved
    end
  end
end
