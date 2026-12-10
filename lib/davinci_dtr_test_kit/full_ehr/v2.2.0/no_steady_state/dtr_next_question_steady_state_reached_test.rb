require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220NextQuestionSteadyStateReachedTest < Inferno::Test
    include QuestionnaireHelper

    # The first set of questions in fixtures/no_steady_state/no_steady_state_next_question_template.json
    # and the answers they settle on. Each is listed before the item it depends on and enabled only
    # once that item has a value, so the client must iterate to reach these values.
    STEADY_STATE_ANSWERS = [
      { link_id: 'steady-state-final', text: 'Final Value', value: 3 },
      { link_id: 'steady-state-middle', text: 'Middle Value', value: 2 },
      { link_id: 'steady-state-start', text: 'Starting Value', value: 1 }
    ].freeze

    id :dtr_full_ehr_v220_nq_steady_state_reached
    title 'Client iterates the first set of questions until a steady state is reached'
    description %(
      The DTR IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-66)
      that, when pre-populated or calculated answers determine whether other items are enabled, DTR
      clients iterate as necessary until a steady state is reached.

      During this test, Inferno verifies that a `$next-question` request the client sent includes the
      steady state of the first set of questions in Inferno's No Steady State Questionnaire: Starting
      Value is 1, Middle Value is 2, and Final Value is 3. Each item is calculated from the item listed
      after it and is enabled only once that item has a value, so a single pass through the items in
      order does not reach these values. The test is skipped if no `$next-question` request included
      an answer to any of these questions.
    )

    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-66'

    def target_tags
      tags = [CLIENT_NEXT_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?

      tags
    end

    run do
      requests = load_tagged_requests(*target_tags).sort_by { |request| request.index.to_i }
      skip_if requests.blank?, 'A $next-question request must be made prior to running this test'

      answered = answered_steady_state_requests(requests)
      skip_if answered.empty?,
              'No $next-question request included an answer to the first set of questions (' \
              "#{expected_answers_display}). Once the client has calculated them, continue the form so that it " \
              'sends them to Inferno.'

      steady_state_number, = answered.find { |_number, answers| steady_state?(answers) }
      latest_number, latest_answers = answered.last
      assert steady_state_number.present?,
             'No $next-question request included the steady state of the first set of questions ' \
             "(#{expected_answers_display}). The latest one to answer them, $next-question request " \
             "#{latest_number}, has #{answers_display(latest_answers)}. Clients must iterate item enabling and " \
             'calculation until a steady state is reached.'

      pass "$next-question request #{steady_state_number} included the steady state of the first set of " \
           "questions (#{expected_answers_display})."
    end

    # [request number, answers by linkId] for each request whose QuestionnaireResponse answers at least
    # one of the first set of questions, numbered by position among all $next-question requests.
    # parsed_operation_bodies leaves out requests whose body is empty or isn't valid JSON.
    def answered_steady_state_requests(requests)
      requests.each_with_index.filter_map do |request, index|
        _request, request_body = parsed_operation_bodies([request], body: :request_body).first
        questionnaire_response = questionnaire_response_from_next_question_request(request_body)
        next if questionnaire_response.nil?

        answers = steady_state_answers(questionnaire_response)
        [index + 1, answers] unless answers.values.all?(&:nil?)
      end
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
      STEADY_STATE_ANSWERS.reverse.map { |expected| "#{expected[:text]} = #{expected[:value]}" }.join(', ')
    end

    def answers_display(answers)
      STEADY_STATE_ANSWERS.reverse.map do |expected|
        value = answers[expected[:link_id]]
        "#{expected[:text]} = #{value.nil? ? 'no answer' : value}"
      end.join(', ')
    end
  end
end
