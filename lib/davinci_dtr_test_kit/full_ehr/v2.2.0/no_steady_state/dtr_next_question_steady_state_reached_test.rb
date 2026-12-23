require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220NextQuestionSteadyStateReachedTest < Inferno::Test
    include QuestionnaireHelper

    # The first set of questions in fixtures/no_steady_state/no_steady_state_next_question_template.json
    # and the answers they settle on. Each value depends on the others, so the client must iterate to
    # reach these values.
    STEADY_STATE_ANSWERS = [
      { link_id: 'steady-state-start', text: 'Starting Value', value: 1 },
      { link_id: 'steady-state-middle', text: 'Middle Value', value: 2 },
      { link_id: 'steady-state-final', text: 'Final Value', value: 3 }
    ].freeze

    id :dtr_full_ehr_v220_nq_steady_state_reached
    title 'Client iterates the first set of questions to a steady state before its second $next-question request'
    description %(
      The DTR IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-66)
      that, when pre-populated or calculated answers determine whether other items are enabled, DTR
      clients iterate as necessary until a steady state is reached.

      Inferno's No Steady State Questionnaire returns its first set of questions in the response to the
      client's initial `$next-question` request. Starting Value becomes 1 once Middle Value has a value,
      Middle Value is Starting Value plus 1 once Final Value has a value, and Final Value is Starting
      Value + Middle Value, enabled once Starting Value is 1. A single pass through the items gives
      Starting Value 0 and Middle Value 0, and only repeated calculation reaches the steady state of
      Starting Value 1, Middle Value 2, and Final Value 3.

      During this test, Inferno verifies that the client's second `$next-question` request, the one after
      the initial request, includes that steady state. Only requests that got a successful (HTTP 200)
      response are counted. The test is skipped if fewer than two `$next-question` requests got one.
    )

    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-66'

    def target_tags
      tags = [CLIENT_NEXT_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?

      tags
    end

    run do
      requests = load_tagged_requests(*target_tags).sort_by { |request| request.index.to_i }
      successful_requests = requests.select { |request| request.status == 200 }
      skip_if successful_requests.blank?,
              'A $next-question request with a successful response must be made prior to running this test'
      skip_if successful_requests.length < 2,
              'Only the initial $next-question request got a successful response. Once the client has ' \
              "calculated the first set of questions (#{expected_answers_display}), continue the form so that " \
              'it sends them to Inferno.'

      second_request = successful_requests[1]
      label = request_label(second_request, requests)
      answers = steady_state_answers_in(second_request)
      assert answers.present?, "#{label} does not contain a QuestionnaireResponse."
      assert steady_state?(answers),
             "#{label} does not include the steady state of the first set of questions " \
             "(#{expected_answers_display}). It has #{answers_display(answers)}. Clients must iterate item " \
             'enabling and calculation until a steady state is reached before continuing the form.'

      pass "#{label} included the steady state of the first set of questions (#{expected_answers_display})."
    end

    # Requests are numbered by position among all of the client's $next-question requests, as on the
    # Requests tab. When an unsuccessful one came first, the message says which request was used.
    def request_label(request, requests)
      number = requests.index(request) + 1
      label = "$next-question request #{number}"
      number == 2 ? label : "#{label} (the second with a successful response)"
    end

    # The answers to the first set of questions in the request's QuestionnaireResponse, or nil when the
    # body is empty or isn't a QuestionnaireResponse or a Parameters resource holding one.
    def steady_state_answers_in(request)
      _request, request_body = parsed_operation_bodies([request], body: :request_body).first
      questionnaire_response = questionnaire_response_from_next_question_request(request_body)
      steady_state_answers(questionnaire_response) if questionnaire_response.present?
    end

    # The value of the first answer to each of the first set of questions, by linkId. Items can be
    # nested under other items or beneath an answer, so nested items are included.
    def steady_state_answers(questionnaire_response)
      response_items =
        Array.wrap(questionnaire_response.item) + nested_questionnaire_response_items(questionnaire_response.item)
      STEADY_STATE_ANSWERS.to_h do |expected|
        answer = response_items.find do |response_item|
          response_item.linkId == expected[:link_id] && response_item.answer.present?
        end&.answer&.first
        [expected[:link_id], answer&.value]
      end
    end

    # Values are compared as numbers so that, e.g., a decimal 2.0 for an integer item still counts.
    def steady_state?(answers)
      STEADY_STATE_ANSWERS.all? do |expected|
        value = answers[expected[:link_id]]
        value.is_a?(Numeric) && value == expected[:value]
      end
    end

    def expected_answers_display
      STEADY_STATE_ANSWERS.map { |expected| "#{expected[:text]} = #{expected[:value]}" }.join(', ')
    end

    def answers_display(answers)
      STEADY_STATE_ANSWERS.map do |expected|
        value = answers[expected[:link_id]]
        "#{expected[:text]} = #{value.nil? ? 'no answer' : value}"
      end.join(', ')
    end
  end
end
