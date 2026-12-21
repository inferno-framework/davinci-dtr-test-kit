require_relative 'expiring_questionnaire_returns'

module DaVinciDTRTestKit
  class DTRFullEHRV220ExpiredQuestionnaireRetrievedTest < Inferno::Test
    include ExpiringQuestionnaireReturns

    id :dtr_full_ehr_v220_expired_questionnaire_retrieved
    title 'Expired Questionnaire retrieved when resuming'
    description %(
      During this test, Inferno verifies that a $questionnaire-package request made while resuming the
      saved QuestionnaireResponse (during the scenario's second request wait) got back the Questionnaire
      retrieved while starting it, now expired: its `effectivePeriod.end` is the time the wait started.

      Inferno returns the expired Questionnaire to any $questionnaire-package request in this step,
      whether or not it names the Questionnaire's canonical, unless the request includes a
      `changedsince` later than the expiry: then the Questionnaire has not changed since that time,
      and Inferno responds that nothing has changed. When this test skips or fails and requests were
      made during the save step, before Inferno expired the Questionnaire, the message says so, since
      the tester may have relaunched DTR too early.
    )

    run do
      retrieved_urls = returned_questionnaires(wait_requests(RESUME_BEFORE_PAUSE_TAG)).map(&:url).compact.uniq
      skip_if retrieved_urls.blank?,
              'Inferno did not return the Expiring Questionnaire while starting the Questionnaire, so there ' \
              'is nothing to resume.'

      requests = wait_requests(RESUME_AFTER_PAUSE_TAG)
      skip_if requests.blank?,
              'No $questionnaire-package request was made while resuming the saved QuestionnaireResponse.' \
              "#{early_resume_hint}"

      expired_returned = returned_questionnaires(requests).any? do |questionnaire|
        retrieved_urls.include?(questionnaire.url) && questionnaire.effectivePeriod&.end.present?
      end
      assert expired_returned,
             'Inferno did not return the expired Questionnaire to any of the $questionnaire-package requests ' \
             'made while resuming. Inferno returns it unless the request asks only for changes since a time ' \
             'after it expired (`changedsince`). See the Requests tab for Inferno\'s responses.' \
             "#{early_resume_hint}"
    end

    # A request made during the save step, before Inferno expired the Questionnaire, usually means the
    # tester relaunched DTR before continuing to the resume step, so the client got the Questionnaire
    # unexpired.
    def early_resume_hint
      early_requests = wait_requests(RESUME_DURING_PAUSE_TAG)
      return '' if early_requests.blank?

      " #{early_requests.length == 1 ? 'One request was' : "#{early_requests.length} requests were"} made " \
        'during the save step, before Inferno expired the Questionnaire: if DTR was relaunched before ' \
        'continuing to the resume step, the client got the Questionnaire before it expired.'
    end
  end
end
