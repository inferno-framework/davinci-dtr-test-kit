require 'davinci_dtr_test_kit/full_ehr/v2.2.0/no_steady_state/dtr_full_ehr_workflow_no_steady_state_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/no_steady_state/dtr_next_question_steady_state_reached_test'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/cql_error/dtr_full_ehr_workflow_cql_error_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/package_questionnaire_templates'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/dtr_full_ehr_suite'
require 'davinci_dtr_test_kit/full_ehr/fixture_loader'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowNoSteadyState do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:options) { described_class.config.options }
  let(:package_fixture) { DaVinciDTRTestKit::FixtureLoader.instance[options[:qp_response_template_fixture]] }
  let(:template_fixture) { DaVinciDTRTestKit::FixtureLoader.instance[options[:nq_questionnaire_template_fixture]] }
  let(:package_bundle) { package_fixture.parameter.find { |param| param.name == 'packagebundle' }.resource }
  let(:package_questionnaire) do
    package_bundle.entry.map(&:resource).find { |resource| resource.is_a?(FHIR::Questionnaire) }
  end
  let(:package_questionnaire_response) do
    package_bundle.entry.map(&:resource).find { |resource| resource.is_a?(FHIR::QuestionnaireResponse) }
  end
  let(:canonical) { 'urn:inferno:dtr-test-kit:no-steady-state-adaptive' }
  let(:placeholder_url) { DaVinciDTRTestKit::InfernoControlExtensions::USE_NEXT_QUESTION_TEMPLATE_URL }
  let(:adaptive_url) { DaVinciDTRTestKit::PackageQuestionnaireTemplates::QUESTIONNAIRE_ADAPTIVE_URL }
  let(:calculated_expression_url) { 'http://hl7.org/fhir/uv/sdc/StructureDefinition/sdc-questionnaire-calculatedExpression' }
  let(:inclusion_criteria_url) { DaVinciDTRTestKit::InfernoControlExtensions::INCLUSION_CRITERIA_URL }
  let(:steady_state_answers) { DaVinciDTRTestKit::DTRFullEHRV220NextQuestionSteadyStateReachedTest::STEADY_STATE_ANSWERS }
  let(:steady_state_link_ids) { steady_state_answers.map { |expected| expected[:link_id] } }
  let(:loop_link_ids) { ['no-steady-state-a', 'no-steady-state-b'] }

  def all_tests(runnable)
    runnable.tests + runnable.groups.flat_map { |group| all_tests(group) }
  end

  def find_test(suffix)
    all_tests(described_class).find { |test| test.id.to_s.end_with?(suffix) }
  end

  def placeholder_canonical(questionnaire)
    questionnaire.extension.find { |extension| extension.url == placeholder_url }&.valueCanonical
  end

  def template_item(link_id)
    template_fixture.item.find { |item| item.linkId == link_id }
  end

  def extension_expression(item, url)
    item.extension.find { |extension| extension.url == url }&.valueExpression
  end

  describe 'the fixtures' do
    it 'build the package Questionnaire from the $next-question template, in a collection Bundle with fullUrls' do
      expect(package_fixture).to be_a(FHIR::Parameters)
      expect(package_bundle.type).to eq('collection')
      expect(package_bundle.entry.map(&:fullUrl)).to all(start_with('urn:uuid:'))
      expect(placeholder_canonical(package_questionnaire)).to eq(canonical)
    end

    it 'include an in-progress QuestionnaireResponse that contains the same placeholder Questionnaire' do
      contained = package_questionnaire_response.contained.find { |resource| resource.is_a?(FHIR::Questionnaire) }

      expect(package_questionnaire_response.status).to eq('in-progress')
      expect(package_questionnaire_response.questionnaire).to eq("##{contained.id}")
      expect(placeholder_canonical(contained)).to eq(canonical)
      expect(contained.derivedFrom).to eq(["#{canonical}|1.0.0"])
      expect(package_questionnaire_response.extension.map(&:url))
        .to include('http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/qr-coverage',
                    'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/intendedUse')
    end

    it 'use a versioned two-stage $next-question template whose questionnaireAdaptive is a valueUrl' do
      adaptive = template_fixture.extension.find { |extension| extension.url == adaptive_url }

      expect(template_fixture).to be_a(FHIR::Questionnaire)
      expect(template_fixture.url).to eq(canonical)
      expect(template_fixture.version).to eq('1.0.0')
      expect(adaptive.valueUrl).to be_present
      expect(adaptive.valueBoolean).to be_nil
      expect(template_fixture.item.map(&:linkId)).to eq(steady_state_link_ids + loop_link_ids)
    end

    it 'declare no meta.profile, so clients cannot depend on it' do
      contained = package_questionnaire_response.contained.find { |resource| resource.is_a?(FHIR::Questionnaire) }

      expect([template_fixture, package_questionnaire, contained].map(&:meta)).to all(be_nil)
    end

    it 'use only FHIRPath calculatedExpressions on read-only, required integer items, so no Libraries are needed' do
      template_fixture.item.each do |item|
        expression = extension_expression(item, calculated_expression_url)

        expect(expression.language).to eq('text/fhirpath')
        expect(item.type).to eq('integer')
        expect(item.readOnly).to be(true)
        expect(item.required).to be(true)
      end
      expect(template_fixture.extension.map(&:url)).to_not include(a_string_including('cqf-library'))
    end

    it 'return the first set of questions in the first $next-question response, with no inclusion criteria' do
      steady_state_link_ids.each do |link_id|
        expect(extension_expression(template_item(link_id), inclusion_criteria_url)).to be_nil
      end
    end

    it 'only enable an item from an item listed before it, so the validator has no ordering warnings' do
      template_fixture.item.each_with_index do |item, index|
        earlier_link_ids = template_fixture.item.first(index).map(&:linkId)

        expect(item.enableWhen.map(&:question)).to all(be_in(earlier_link_ids))
      end
    end

    it 'calculate the first set from each other, so it needs several passes to settle' do
      value = ->(link_id) { "%resource.repeat(item).where(linkId = '#{link_id}').answer.value" }
      start, middle, final = steady_state_link_ids.map { |link_id| template_item(link_id) }

      expect(extension_expression(start, calculated_expression_url).expression)
        .to eq("iif(#{value['steady-state-middle']}.exists(), 1, 0)")
      expect(extension_expression(middle, calculated_expression_url).expression)
        .to eq("#{value['steady-state-start']}.first() + iif(#{value['steady-state-final']}.exists(), 1, 0)")
      expect(extension_expression(final, calculated_expression_url).expression)
        .to eq("#{value['steady-state-start']}.first() + #{value['steady-state-middle']}.first()")
      expect([start, middle].map(&:enableWhen)).to all(be_empty)
      expect(final.enableWhen.map { |condition| [condition.question, condition.operator, condition.answerInteger] })
        .to eq([['steady-state-start', '=', 1]])
    end

    it 'settle the first set at the values the steady state test expects' do
      # Pass 1 gives Starting Value 0 and Middle Value 0, with Final Value not yet enabled; pass 2 gives
      # 1, 1 and 2; pass 3 gives 1, 2 and 3, which pass 4 doesn't change.
      expect(steady_state_answers.to_h { |expected| [expected[:link_id], expected[:value]] })
        .to eq('steady-state-start' => 1, 'steady-state-middle' => 2, 'steady-state-final' => 3)
    end

    it 'return the loop only once a request has Final Value 3' do
      loop_link_ids.each do |link_id|
        expect(extension_expression(template_item(link_id), inclusion_criteria_url).expression)
          .to eq("item.where(linkId = 'steady-state-final').answer.value = 3")
      end
    end

    it 'calculate each loop item from the other, starting from 0 when the other has no value, so it never settles' do
      loop_link_ids.zip(loop_link_ids.reverse).each do |link_id, other|
        expression = extension_expression(template_item(link_id), calculated_expression_url).expression

        expect(expression).to start_with("iif(%resource.repeat(item).where(linkId = '#{other}').answer.value.exists()")
        expect(expression).to end_with(', 0) + 1')
        expect(expression).to_not include(link_id)
        expect(template_item(link_id).enableWhen).to be_empty
      end
    end
  end

  describe 'group wiring' do
    it 'extends the error scenario group, which builds on the standard adaptive group' do
      expect(described_class.superclass).to eq(DaVinciDTRTestKit::DTRFullEHRV220AbstractErrorScenario)
      expect(described_class).to be < DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive
      expect(described_class.groups.map(&:title))
        .to eq(['Interaction', '$questionnaire-package', '$next-question', '$log-questionnaire-errors'])
    end

    it 'keeps the package and next-question validation and adds the scenario tests in order' do
      test_ids = described_class.groups.map { |group| group.tests.map { |test| test.id.to_s.split('-').last } }

      expect(test_ids).to eq(
        [
          ['dtr_full_ehr_v220_no_steady_state_interaction_wait'],
          ['dtr_full_ehr_v220_qp_request_validation', 'dtr_full_ehr_v220_qp_response_validation'],
          ['dtr_full_ehr_v220_nq_request_validation', 'dtr_full_ehr_v220_nq_response_validation',
           'dtr_full_ehr_v220_nq_steady_state_reached', 'dtr_full_ehr_v220_nq_stopped_after_no_steady_state'],
          ['dtr_full_ehr_v220_no_steady_state_log_errors_request_validation',
           'dtr_full_ehr_v220_log_errors_no_phi_attestation']
        ]
      )
    end

    it 'removes the rendering attestation and the completion check, which need a completed form' do
      test_ids = all_tests(described_class).map { |test| test.id.to_s }

      expect(test_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_ui_display_and_interaction'))
      expect(test_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_adaptive_questionnaires_completed'))
      expect(test_ids.count { |id| id.end_with?('interaction_wait') }).to eq(1)
    end

    it 'leaves the standard adaptive group and the CQL error group as they were' do
      adaptive_ids = all_tests(DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive).map { |test| test.id.to_s }
      cql_error_tests = all_tests(DaVinciDTRTestKit::DTRFullEHRV220WorkflowCQLError)
      cql_error_log_test = cql_error_tests
        .find { |test| test.id.to_s.end_with?('dtr_full_ehr_v220_log_errors_request_validation') }

      expect(adaptive_ids).to include(a_string_ending_with('dtr_full_ehr_v220_ui_display_and_interaction'))
      expect(adaptive_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_nq_steady_state_reached'))
      expect(cql_error_tests.map { |test| test.id.to_s }).to_not include(a_string_including('no_steady_state'))
      expect(cql_error_log_test.verifies_requirements).to include('hl7.fhir.us.davinci-dtr_2.2.0@spec-78')
      expect(cql_error_log_test.verifies_requirements).to_not include('hl7.fhir.us.davinci-dtr_2.2.0@spec-67')
      expect(cql_error_log_test.description).to include('malformed CQL')
    end

    it 'tags the workflow, excludes it from must support coverage, and replaces the wait instructions' do
      expect(options[:dtr_workflow_tag]).to eq('no_steady_state')
      expect(options[:dtr_exclude_from_questionnaire_must_support]).to be(true)
      expect(options[:qp_single_use]).to be(true)
      expect(options).to_not include(:interaction_message)
      expect(options[:interaction_attestation][:instructions]).to include("Inferno's No Steady")
      expect(options[:interaction_attestation][:instructions])
        .to include('Starting Value 1', 'Middle Value 2', 'Final Value 3')
      expect(options[:interaction_attestation][:statement]).to include('prevented further completion of the form')
      expect(options[:interaction_attestation].values.join).to_not include('%<')
    end

    it 'marks the wait as a tester-initiated exchange that the tester confirms by visual inspection' do
      wait_test = find_test('dtr_full_ehr_v220_no_steady_state_interaction_wait')

      expect(wait_test.tester_initiated_exchange?).to be(true)
      expect(wait_test.visual_inspection?).to be(true)
      expect(wait_test.description.squish)
        .to include('the tester confirms via visual inspection that the user was notified')
      expect(all_tests(described_class).reject { |test| test == wait_test }.map(&:visual_inspection?))
        .to all(be(false))
    end

    it 'links the attestations and the mechanical checks to their requirements' do
      expect(find_test('dtr_full_ehr_v220_no_steady_state_interaction_wait').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-67'])
      expect(find_test('dtr_full_ehr_v220_nq_steady_state_reached').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-66'])
      expect(find_test('dtr_full_ehr_v220_nq_stopped_after_no_steady_state').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-67'])
      expect(find_test('dtr_full_ehr_v220_no_steady_state_log_errors_request_validation').verifies_requirements)
        .to contain_exactly('hl7.fhir.us.davinci-dtr_2.2.0@oper-1', 'hl7.fhir.us.davinci-dtr_2.2.0@oper-3',
                            'hl7.fhir.us.davinci-dtr_2.2.0@spec-67')
      expect(find_test('dtr_full_ehr_v220_log_errors_no_phi_attestation').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@oper-2-B'])
    end

    it 'describes the logged error as the Questionnaire that cannot reach a steady state, not malformed CQL' do
      description = find_test('dtr_full_ehr_v220_no_steady_state_log_errors_request_validation').description

      expect(description).to include('#ci-c-spec-67', 'steady state cannot be reached')
      expect(description).to_not include('malformed CQL')
    end

    it 'is in the Error Handling group of the v2.2.0 client suite, after the CQL error groups' do
      suite_groups = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
      error_handling = suite_groups.find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_error_handling') }
      scenarios = suite_groups.find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_questionnaire_workflows') }

      expect(error_handling.groups.map { |group| group.id.to_s.split('-').last })
        .to eq(['dtr_full_ehr_v220_workflow_cql_error', 'dtr_full_ehr_v220_workflow_cql_prepopulation_error',
                'dtr_full_ehr_v220_workflow_no_steady_state'])
      expect(scenarios.groups.map { |group| group.id.to_s })
        .to_not include(a_string_ending_with('dtr_full_ehr_v220_workflow_no_steady_state'))
    end
  end

  describe 'the $log-questionnaire-errors request check when no request was made' do
    let(:result) { repo_create(:result, test_session_id: test_session.id) }
    # The copy mounted in the suite, which has the group's config.
    let(:log_errors_test) do
      error_handling = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
        .find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_error_handling') }
      all_tests(error_handling)
        .find { |test| test.id.to_s.end_with?('dtr_full_ehr_v220_no_steady_state_log_errors_request_validation') }
    end

    def create_nq_request(*link_ids)
      repo_create(
        :request,
        direction: 'incoming',
        url: '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question',
        test_session_id: test_session.id,
        result:,
        request_body: '{}',
        response_body: {
          resourceType: 'QuestionnaireResponse',
          status: 'in-progress',
          contained: [{ resourceType: 'Questionnaire', id: 'q', status: 'draft',
                        item: link_ids.map { |link_id| { linkId: link_id, type: 'integer' } } }]
        }.to_json,
        tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'no_steady_state'],
        status: 200
      )
    end

    it 'skips, without mentioning CQL, when Inferno never returned Value A and Value B' do
      create_nq_request(*steady_state_link_ids)

      result = run(log_errors_test)

      expect(result.result).to eq('skip')
      expect(result.result_message).to eq(
        'No $log-questionnaire-errors request was made, and no $next-question response returned Value A ' \
        'and Value B, so the client had no error to report.'
      )
    end

    it 'fails when Inferno returned Value A and Value B and the client reported nothing' do
      create_nq_request(*steady_state_link_ids)
      create_nq_request(*steady_state_link_ids, *loop_link_ids)

      result = run(log_errors_test)

      expect(result.result).to eq('fail')
      expect(result.result_message).to include('Inferno returned Value A and Value B')
      expect(result.result_message).to_not include('CQL')
    end
  end

  describe 'the interaction wait' do
    let(:client_id) { 'no-steady-state-spec-client' }
    # The copy mounted in the suite, whose parent groups are registered.
    let(:wait_test) do
      error_handling = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
        .find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_error_handling') }
      all_tests(error_handling)
        .find { |test| test.id.to_s.end_with?('dtr_full_ehr_v220_no_steady_state_interaction_wait') }
    end

    before do
      allow_any_instance_of(DaVinciDTRTestKit::URLs).to receive(:suite_id).and_return(suite_id)
    end

    it 'gives the scenario steps and asks for a true or false attestation in the standard format' do
      result = run(wait_test, client_id:)

      expect(result.result).to eq('wait')
      expect(result.result_message)
        .to start_with("Inferno will wait while the tester uses the DTR client to begin completion of Inferno's No")
      expect(result.result_message).to include(
        "to continue to Inferno's evaluation of the interaction:\n\nI attest that the DTR client stopped " \
        'automatically populating the Questionnaire, notified the user of an issue with the Questionnaire, and ' \
        'prevented further completion of the form.'
      )
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_pass\?token=#{client_id}\) if the above statement is \*\*true\*\*})
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_fail\?token=#{client_id}\) if the above statement is \*\*false\*\*})
      expect(result.result_message).to include("\n### Endpoints\n")
      expect(result.result_message).to include('Log Questionnaire Errors Operation')
      expect(result.result_message).to_not include('completed and saved to the EHR')
    end

    it 'keeps every line of the message out of markdown code-block indentation' do
      result = run(wait_test, client_id:)

      expect(result.result_message.lines.grep(/\A {4,}\S/)).to be_empty
    end
  end
end
