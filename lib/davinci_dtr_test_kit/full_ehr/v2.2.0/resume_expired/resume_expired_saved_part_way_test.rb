require_relative '../../../tags'
require_relative 'expired_questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220ResumeExpiredSavedPartWayTest < Inferno::Test
    include ExpiredQuestionnaireHelper

    # Question linkIds of version 1 in fixtures/resume_expired/resume_expired_adaptive_next_question_templates.json.
    QUESTION_1 = 'question-1'.freeze
    QUESTION_2 = 'question-2'.freeze

    id :dtr_full_ehr_v220_resume_expired_saved_part_way
    title 'Client saves the QuestionnaireResponse part-way through'
    description %(
      For the client to have work-in-progress to stop when its Questionnaire expires, the
      QuestionnaireResponse must have been saved before it was complete.

      During this test, Inferno verifies from the $next-question requests made before the
      QuestionnaireResponse was saved that question 1 was answered and question 2 was not.
    )

    run do
      requests = load_tagged_requests(*scenario_tags(CLIENT_NEXT_TAG, RESUME_BEFORE_PAUSE_TAG))
      skip_if requests.blank?, 'No $next-question requests were made before the QuestionnaireResponse was saved.'

      assert requests.any? { |request| answer(request, QUESTION_1).present? },
             'Before the QuestionnaireResponse was saved, no $next-question request included an answer to ' \
             'question 1, so Inferno never returned question 2.'
      assert requests.none? { |request| answer(request, QUESTION_2).present? },
             'Question 2 was answered before the QuestionnaireResponse was saved. Save it and close DTR ' \
             'after question 2 is returned, without answering question 2.'
    end
  end
end
