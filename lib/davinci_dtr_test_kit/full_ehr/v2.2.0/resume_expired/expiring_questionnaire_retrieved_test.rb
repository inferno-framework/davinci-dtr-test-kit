require_relative 'expiring_questionnaire_returns'

module DaVinciDTRTestKit
  class DTRFullEHRV220ExpiringQuestionnaireRetrievedTest < Inferno::Test
    include ExpiringQuestionnaireReturns

    id :dtr_full_ehr_v220_expiring_questionnaire_retrieved
    title 'Questionnaire retrieved before it expired'
    description %(
      During this test, Inferno verifies that a $questionnaire-package request made while starting the
      Questionnaire (during the scenario's first wait) got Inferno's Expiring Questionnaire, before
      Inferno expired it.
    )

    run do
      requests = wait_requests(RESUME_BEFORE_PAUSE_TAG)
      skip_if requests.blank?,
              'No $questionnaire-package request was made while starting the Questionnaire.'

      assert returned_questionnaires(requests).any? { |questionnaire| questionnaire.effectivePeriod&.end.blank? },
             'Inferno did not return the Expiring Questionnaire to any of the $questionnaire-package requests ' \
             'made while starting the Questionnaire. See the Requests tab for Inferno\'s responses.'
    end
  end
end
