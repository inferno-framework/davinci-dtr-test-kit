require_relative 'questionnaire_helper'

module DaVinciDTRTestKit
  # Reads what a client sent and got back in $next-question requests: the answers in the
  # QuestionnaireResponse it sent, the Questionnaire it was completing, and whether Inferno marked the
  # response `completed`. Shared by the Resume a Questionnaire and Resume an Expired Questionnaire tests.
  module NextQuestionRequestAnswers
    include QuestionnaireHelper

    # The first answer to the item with this linkId, at any depth, as a string.
    def answer(request, link_id)
      questionnaire_response = request_questionnaire_response(request)
      return if questionnaire_response.nil?

      items = questionnaire_response.item + nested_questionnaire_response_items(questionnaire_response.item)
      item = items.find { |candidate| candidate.linkId == link_id }
      return if item.nil?

      item.answer.filter_map(&:value).first&.to_s.presence
    end

    def request_questionnaire_response(request)
      return if request.request_body.blank?

      questionnaire_response_from_next_question_request(FHIR.from_contents(request.request_body))
    rescue JSON::ParserError
      nil
    end

    # The canonical (url|version) of the Questionnaire contained in the QuestionnaireResponse sent.
    def request_questionnaire_canonical(request)
      questionnaire = contained_questionnaire_from_questionnaire_response(request_questionnaire_response(request))
      questionnaire_canonical_url(questionnaire) if questionnaire.present?
    end

    # Problems with a QuestionnaireResponse that should have been saved after the first question was
    # answered and the second returned, but before the second was answered. `second_question_hint` ends
    # the message about an answered second question, saying when to answer it instead.
    def saved_part_way_errors(requests, first_question:, second_question:, second_question_hint:)
      errors = []
      unless requests.any? { |request| answer(request, first_question).present? }
        errors << 'Before the QuestionnaireResponse was saved, no $next-question request included an answer ' \
                  'to question 1, so Inferno never returned question 2.'
      end
      if requests.any? { |request| answer(request, second_question).present? }
        errors << 'Question 2 was answered before the QuestionnaireResponse was saved. Save it and close DTR ' \
                  "after question 2 is returned, #{second_question_hint}."
      end
      errors
    end

    def completed?(request)
      return false if request.response_body.blank?

      questionnaire_response_from_next_question_response(FHIR.from_contents(request.response_body))
        &.status == 'completed'
    rescue JSON::ParserError
      false
    end
  end
end
