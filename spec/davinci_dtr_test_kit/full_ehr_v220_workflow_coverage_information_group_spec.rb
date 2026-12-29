require 'davinci_dtr_test_kit/full_ehr/v2.2.0/coverage_information/dtr_full_ehr_workflow_coverage_information_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/dtr_full_ehr_suite'
require 'davinci_dtr_test_kit/full_ehr/fixture_loader'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowCoverageInformation do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:options) { described_class.config.options }
  let(:package_fixture) { DaVinciDTRTestKit::FixtureLoader.instance[options[:qp_response_template_fixture]] }
  let(:template_fixture) { DaVinciDTRTestKit::FixtureLoader.instance[options[:nq_questionnaire_template_fixture]] }
  let(:package_parameter) { package_fixture.parameter.find { |param| param.name == 'packagebundle' } }
  let(:outcome_parameter) { package_fixture.parameter.find { |param| param.name == 'outcome' } }
  let(:package_bundle) { package_parameter.resource }
  let(:package_questionnaire) do
    package_bundle.entry.map(&:resource).find { |resource| resource.is_a?(FHIR::Questionnaire) }
  end
  let(:package_questionnaire_response) do
    package_bundle.entry.map(&:resource).find { |resource| resource.is_a?(FHIR::QuestionnaireResponse) }
  end
  let(:canonical) do
    'https://inferno.healthit.gov/test-kits/davinci-dtr/Questionnaire/inferno-coverage-information-adaptive-questionnaire'
  end
  let(:control_extensions) { DaVinciDTRTestKit::InfernoControlExtensions }
  let(:adaptive_url) { DaVinciDTRTestKit::PackageQuestionnaireTemplates::QUESTIONNAIRE_ADAPTIVE_URL }
  let(:qr_context_url) { 'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/qr-context' }
  let(:coverage_information_url) { DaVinciDTRTestKit::ReturnedCoverageInformation::COVERAGE_INFORMATION_URL }
  let(:wrappers) do
    wrapper_url = control_extensions::QUESTIONNAIRE_RESPONSE_EXTENSION_URL
    template_fixture.extension.select { |extension| extension.url == wrapper_url }
  end

  def all_tests(runnable)
    runnable.tests + runnable.groups.flat_map { |group| all_tests(group) }
  end

  def find_test(suffix)
    all_tests(described_class).find { |test| test.id.to_s.end_with?(suffix) }
  end

  def criteria(element)
    control_extensions.find_extension(element, control_extensions::INCLUSION_CRITERIA_URL)&.valueExpression&.expression
  end

  def coverage_information(wrapper)
    wrapper.extension.find { |extension| extension.url == coverage_information_url }
  end

  def details(coverage_information)
    coverage_information.extension.to_h { |detail| [detail.url, detail.value] }
  end

  describe 'the fixtures' do
    it 'build the package Questionnaire from the $next-question template, in a collection Bundle with fullUrls' do
      placeholder_url = control_extensions::USE_NEXT_QUESTION_TEMPLATE_URL

      expect(package_bundle.type).to eq('collection')
      expect(package_bundle.entry.map(&:fullUrl)).to all(start_with('urn:uuid:'))
      expect(control_extensions.find_extension(package_questionnaire, placeholder_url).valueCanonical).to eq(canonical)
    end

    it 'return the package only for a request with an order that the context extension can reference' do
      expect(criteria(package_parameter)).to start_with("parameter.where(name = 'order').resource.where(")
      expect(criteria(package_parameter)).to end_with('and id.exists()).first().exists()')
      expect(criteria(outcome_parameter)).to eq("#{criteria(package_parameter)}.not()")
      expect(outcome_parameter.resource.issue.first.details.text).to include("'order' parameter")
    end

    it 'link the order to the in-progress QuestionnaireResponse in its context extension, built from two tokens' do
      context = package_questionnaire_response.extension.find { |extension| extension.url == qr_context_url }
      order = criteria(package_parameter).delete_suffix('.exists()')

      expect(package_questionnaire_response.status).to eq('in-progress')
      expect(context.valueReference.reference).to eq("{{#{order}.type().name}}/{{#{order}.id}}")
      expect(context.valueReference.type).to eq("{{#{order}.type().name}}")
      expect(package_questionnaire_response.extension.map(&:url))
        .to include('http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/qr-coverage',
                    'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/intendedUse')
    end

    it 'contain the placeholder Questionnaire in the QuestionnaireResponse, derived from the versioned template' do
      contained = package_questionnaire_response.contained.find { |resource| resource.is_a?(FHIR::Questionnaire) }

      expect(package_questionnaire_response.questionnaire).to eq("##{contained.id}")
      expect(contained.derivedFrom).to eq(["#{canonical}|1.0.0"])
    end

    it 'use a versioned $next-question template whose questionnaireAdaptive is a valueUrl' do
      adaptive = template_fixture.extension.find { |extension| extension.url == adaptive_url }

      expect(template_fixture.url).to eq(canonical)
      expect(template_fixture.version).to eq('1.0.0')
      expect(adaptive.valueUrl).to be_present
    end

    it 'ask a single required question whether to issue the prior authorization number' do
      item = template_fixture.item.first

      expect(template_fixture.item.length).to eq(1)
      expect(item.type).to eq('choice')
      expect(item.required).to be(true)
      expect(item.text).to include('Would you like the prior authorization number to be issued?')
      expect(item.answerOption.map { |option| option.valueCoding.code }).to eq(%w[Y N])
    end

    # Like the other scenarios, the package Questionnaire has no items, so the first $next-question
    # response returns the question. The Payer Server suite, used as the client when running the suites
    # against each other, answers only items returned by $next-question.
    it 'return the question from $next-question rather than in the package' do
      item = template_fixture.item.first

      expect(control_extensions.find_extension(item, control_extensions::INCLUDE_IN_PACKAGE_URL)).to be_nil
      expect(criteria(item)).to be_nil
    end

    it 'add coverage information with the prior authorization number to the response completed with Yes' do
      yes = wrappers.find { |wrapper| criteria(wrapper).include?("code = 'Y'") }

      expect(criteria(yes)).to start_with("status = 'completed' and ")
      expect(details(coverage_information(yes))).to include('covered' => 'covered', 'pa-needed' => 'satisfied',
                                                            'satisfied-pa-id' => 'INFERNO-PA-0001',
                                                            'date' => '{{today()}}')
    end

    it 'add coverage information without a prior authorization determination to the response completed with No' do
      no = wrappers.find { |wrapper| criteria(wrapper).include?("code = 'N'") }

      expect(criteria(no)).to start_with("status = 'completed' and ")
      expect(details(coverage_information(no))).to include('covered' => 'covered')
      expect(details(coverage_information(no)).keys).to_not include('pa-needed', 'satisfied-pa-id')
    end

    it 'refer to the Coverage in the QuestionnaireResponse qr-coverage extension, with the same assertion id' do
      wrappers.each do |wrapper|
        coverage = coverage_information(wrapper).extension.find { |detail| detail.url == 'coverage' }

        expect(coverage.valueReference.reference).to include("url = 'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/qr-coverage'")
        expect(details(coverage_information(wrapper))['coverage-assertion-id']).to eq('INFERNO-CA-0001')
      end
      expect(wrappers.length).to eq(2)
    end

    it 'declare no meta.profile, so clients cannot depend on it' do
      contained = package_questionnaire_response.contained.find { |resource| resource.is_a?(FHIR::Questionnaire) }

      expect([template_fixture, package_questionnaire, contained].map(&:meta)).to all(be_nil)
    end
  end

  describe 'group wiring' do
    it 'extends the standard adaptive group' do
      expect(described_class.superclass).to eq(DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive)
      expect(described_class.groups.map(&:title)).to eq(['Interaction', '$questionnaire-package', '$next-question'])
    end

    it 'puts the visual inspections between the wait and the completion check' do
      interaction_ids = described_class.groups.first.tests.map { |test| test.id.to_s.split('-').last }

      expect(interaction_ids).to eq(%w[dtr_full_ehr_v220_coverage_information_interaction_wait
                                       dtr_full_ehr_v220_coverage_information_inspect_display
                                       dtr_full_ehr_v220_coverage_information_inspect_flag_invalid
                                       dtr_full_ehr_v220_adaptive_questionnaires_completed])
    end

    it 'checks the order after validating the $questionnaire-package exchange' do
      package_ids = described_class.groups[1].tests.map { |test| test.id.to_s.split('-').last }

      expect(package_ids).to eq(%w[dtr_full_ehr_v220_qp_request_validation dtr_full_ehr_v220_qp_response_validation
                                   dtr_full_ehr_v220_coverage_information_qp_order])
    end

    it 'flags the wait as a tester-initiated exchange, but not as a visual inspection' do
      wait = find_test('dtr_full_ehr_v220_coverage_information_interaction_wait')

      expect(wait.tester_initiated_exchange?).to be(true)
      expect(wait.visual_inspection?).to be(false)
    end

    it 'removes the general rendering attestation' do
      test_ids = all_tests(described_class).map { |test| test.id.to_s }

      expect(test_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_ui_display_and_interaction'))
    end

    it 'flags the inspections and links them to their requirements' do
      display = find_test('dtr_full_ehr_v220_coverage_information_inspect_display')
      flag_invalid = find_test('dtr_full_ehr_v220_coverage_information_inspect_flag_invalid')

      expect([display, flag_invalid].map(&:visual_inspection?)).to all(be(true))
      expect(display.verifies_requirements)
        .to contain_exactly('hl7.fhir.us.davinci-dtr_2.2.0@spec-46', 'hl7.fhir.us.davinci-dtr_2.2.0@spec-154')
      expect(flag_invalid.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-44'])
    end

    # The tester continues once the form is complete: the endpoint doesn't end the wait by checking its
    # own response, and the inspections skip when the coverage information they need wasn't returned.
    it 'tags the workflow, waits for the tester to continue, and allows a retry without an order' do
      expect(options[:dtr_workflow_tag]).to eq('coverage_information')
      expect(options).to_not include(:continue_after_questionnaire_completed)
      expect(options[:qp_single_use]).to be_nil
      expect(options[:dtr_exclude_from_questionnaire_must_support]).to be_nil
      expect(options).to_not include(:interaction_attestation)
      expect(options[:interaction_message]).to include('%<continuation_url>s')
    end

    it 'is in the Questionnaire Scenarios group of the v2.2.0 client suite' do
      scenarios = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
        .find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_questionnaire_workflows') }

      expect(scenarios.groups.last.id.to_s).to end_with('dtr_full_ehr_v220_workflow_coverage_information')
    end
  end

  describe 'the interaction wait' do
    let(:client_id) { 'coverage-information-spec-client' }
    # The copy mounted in the suite, whose parent groups are registered.
    let(:wait_test) do
      scenarios = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
        .find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_questionnaire_workflows') }
      all_tests(scenarios).find do |test|
        test.id.to_s.end_with?('dtr_full_ehr_v220_coverage_information_interaction_wait')
      end
    end

    before do
      allow_any_instance_of(DaVinciDTRTestKit::URLs).to receive(:suite_id).and_return(suite_id)
    end

    it 'asks the tester to launch DTR for an order and answer Yes, with a link to continue' do
      result = run(wait_test, client_id:)

      expect(result.result).to eq('wait')
      expect(result.result_message)
        .to start_with("Inferno will wait while the tester uses the DTR client to complete Inferno's Coverage")
      expect(result.result_message).to include('Launch DTR for an order')
      expect(result.result_message).to include('Answer **Yes**')
      expect(result.result_message).to_not include('continues automatically')
      expect(result.result_message)
        .to match(%r{Once the form is complete, \[click here\]\(\S+/resume_pass\?token=#{client_id}\) to continue})
      expect(result.result_message).to_not include('resume_fail', 'I attest')
      expect(result.result_message).to include("\n### Endpoints\n")
    end

    it 'keeps every line of the message out of markdown code-block indentation' do
      result = run(wait_test, client_id:)

      expect(result.result_message.lines.grep(/\A {4,}\S/)).to be_empty
    end
  end
end
