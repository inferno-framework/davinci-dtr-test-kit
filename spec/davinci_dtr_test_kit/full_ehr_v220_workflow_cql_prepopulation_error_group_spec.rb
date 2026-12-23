require 'davinci_dtr_test_kit/full_ehr/v2.2.0/cql_prepopulation_error/' \
        'dtr_full_ehr_workflow_cql_prepopulation_error_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/package_questionnaire_templates'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/dtr_full_ehr_suite'
require 'davinci_dtr_test_kit/full_ehr/fixture_loader'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowCQLPrepopulationError do # rubocop:disable RSpec/SpecFilePathFormat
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
  let(:canonical) { 'urn:inferno:dtr-test-kit:cql-prepopulation-error-adaptive' }
  let(:placeholder_url) { DaVinciDTRTestKit::InfernoControlExtensions::USE_NEXT_QUESTION_TEMPLATE_URL }
  let(:adaptive_url) { DaVinciDTRTestKit::PackageQuestionnaireTemplates::QUESTIONNAIRE_ADAPTIVE_URL }
  let(:initial_expression_url) { 'http://hl7.org/fhir/uv/sdc/StructureDefinition/sdc-questionnaire-initialExpression' }
  let(:error_link_id) { DaVinciDTRTestKit::DTRFullEHRV220CQLPrepopulationErrorManualAnswerTest::PREPOPULATION_ERROR_LINK_ID }

  def all_tests(runnable)
    runnable.tests + runnable.groups.flat_map { |group| all_tests(group) }
  end

  def find_test(suffix)
    all_tests(described_class).find { |test| test.id.to_s.end_with?(suffix) }
  end

  def placeholder_canonical(questionnaire)
    questionnaire.extension.find { |extension| extension.url == placeholder_url }&.valueCanonical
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

    it 'use a versioned $next-question template whose questionnaireAdaptive is a valueUrl' do
      adaptive = template_fixture.extension.find { |extension| extension.url == adaptive_url }

      expect(template_fixture).to be_a(FHIR::Questionnaire)
      expect(template_fixture.url).to eq(canonical)
      expect(template_fixture.version).to eq('1.0.0')
      expect(adaptive.valueUrl).to be_present
      expect(adaptive.valueBoolean).to be_nil
    end

    it 'ask a single required question that the manual answer test watches for' do
      expect(template_fixture.item.map(&:linkId)).to eq([error_link_id])
      expect(template_fixture.item.first.type).to eq('string')
      expect(template_fixture.item.first.required).to be(true)
      expect(template_fixture.item.first.readOnly).to_not be(true)
    end

    it 'put malformed CQL only in the initialExpression, so the CQL is used only for pre-population' do
      extensions = template_fixture.item.first.extension

      expect(extensions.map(&:url)).to eq([initial_expression_url])
      expect(extensions.first.valueExpression.language).to eq('text/cql')
      expect(extensions.first.valueExpression.expression).to end_with('+')
    end

    it 'declare no meta.profile, so clients cannot depend on it' do
      contained = package_questionnaire_response.contained.find { |resource| resource.is_a?(FHIR::Questionnaire) }

      expect([template_fixture, package_questionnaire, contained].map(&:meta)).to all(be_nil)
    end
  end

  describe 'group wiring' do
    it 'extends the error scenario group, which builds on the standard adaptive group' do
      expect(described_class.superclass).to eq(DaVinciDTRTestKit::DTRFullEHRV220AbstractErrorScenario)
      expect(described_class).to be < DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive
      expect(described_class.groups.map(&:title))
        .to eq(['Interaction', '$questionnaire-package', '$next-question', '$log-questionnaire-errors'])
    end

    it 'tells the $log-questionnaire-errors tests which item has the malformed CQL' do
      expect(described_class.config.options[:cql_error_item_link_id]).to eq('prepopulation-error-last-name')
    end

    it 'keeps the package and next-question validation, and adds the scenario tests' do
      test_ids = all_tests(described_class).map { |test| test.id.to_s }

      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_cql_prepopulation_error_interaction_wait'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_cql_prepopulation_error_manual_answer'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_qp_request_validation'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_qp_response_validation'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_nq_request_validation'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_nq_response_validation'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_log_errors_request_validation'))
      expect(test_ids).to include(a_string_ending_with('dtr_full_ehr_v220_log_errors_no_phi_attestation'))
    end

    it 'removes the rendering attestation and the standard completion check, and does not expect the client ' \
       'to stop the form' do
      test_ids = all_tests(described_class).map { |test| test.id.to_s }

      expect(test_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_ui_display_and_interaction'))
      expect(test_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_adaptive_questionnaires_completed'))
      expect(test_ids).to_not include(a_string_ending_with('dtr_full_ehr_v220_nq_stopped_after_cql_error'))
      expect(test_ids.count { |id| id.end_with?('interaction_wait') }).to eq(1)
    end

    it 'leaves the standard adaptive group as it was' do
      adaptive_ids = all_tests(DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive).map { |test| test.id.to_s }

      expect(adaptive_ids).to include(a_string_ending_with('dtr_full_ehr_v220_ui_display_and_interaction'))
      expect(adaptive_ids)
        .to_not include(a_string_ending_with('dtr_full_ehr_v220_cql_prepopulation_error_manual_answer'))
    end

    it 'tags the workflow, excludes it from must support coverage, and replaces the wait instructions' do
      expect(options[:dtr_workflow_tag]).to eq('cql_prepopulation_error')
      expect(options[:dtr_exclude_from_questionnaire_must_support]).to be(true)
      expect(options[:qp_single_use]).to be(true)
      expect(options).to_not include(:interaction_message)
      expect(options[:interaction_attestation][:instructions]).to include("Inferno's CQL Pre-population Error")
      expect(options[:interaction_attestation][:statement]).to include('warned the user that pre-population failed')
      expect(options[:interaction_attestation].values.join).to_not include('PHI', '%<')
    end

    it 'links the attestations and the mechanical checks to their requirements' do
      expect(find_test('dtr_full_ehr_v220_cql_prepopulation_error_interaction_wait').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-79'])
      expect(find_test('dtr_full_ehr_v220_cql_prepopulation_error_manual_answer').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-79'])
      expect(find_test('dtr_full_ehr_v220_log_errors_no_phi_attestation').verifies_requirements)
        .to eq(['hl7.fhir.us.davinci-dtr_2.2.0@oper-2-B'])
      expect(find_test('dtr_full_ehr_v220_log_errors_request_validation').verifies_requirements)
        .to contain_exactly('hl7.fhir.us.davinci-dtr_2.2.0@oper-1', 'hl7.fhir.us.davinci-dtr_2.2.0@oper-3',
                            'hl7.fhir.us.davinci-dtr_2.2.0@spec-78')
    end

    it 'is in the Error Handling group of the v2.2.0 client suite, after the CQL Error group' do
      suite_groups = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
      error_handling = suite_groups.find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_error_handling') }
      scenarios = suite_groups.find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_questionnaire_workflows') }

      expect(error_handling.groups.map { |group| group.id.to_s }.first(2))
        .to match([a_string_ending_with('dtr_full_ehr_v220_workflow_cql_error'),
                   a_string_ending_with('dtr_full_ehr_v220_workflow_cql_prepopulation_error')])
      expect(scenarios.groups.map { |group| group.id.to_s })
        .to_not include(a_string_ending_with('dtr_full_ehr_v220_workflow_cql_prepopulation_error'))
    end
  end

  describe 'the interaction wait' do
    let(:client_id) { 'cql-prepopulation-error-spec-client' }
    let(:wait_test) do
      error_handling = DaVinciDTRTestKit::DTRFullEHRSuiteV220.groups
        .find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_error_handling') }
      all_tests(error_handling)
        .find { |test| test.id.to_s.end_with?('dtr_full_ehr_v220_cql_prepopulation_error_interaction_wait') }
    end

    before do
      allow_any_instance_of(DaVinciDTRTestKit::URLs).to receive(:suite_id).and_return(suite_id)
    end

    it 'gives the scenario steps and asks for a true or false attestation in the standard format' do
      result = run(wait_test, client_id:)

      expect(result.result).to eq('wait')
      expect(result.result_message)
        .to start_with("Inferno will wait while the tester uses the DTR client to complete\nInferno's CQL")
      expect(result.result_message).to include(
        "to continue to Inferno's evaluation of the interaction:\n\nI attest that the DTR client warned the " \
        'user that pre-population failed for the Patient Last Name question'
      )
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_pass\?token=#{client_id}\) if the above statement is \*\*true\*\*})
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_fail\?token=#{client_id}\) if the above statement is \*\*false\*\*})
      expect(result.result_message).to include('Log Questionnaire Errors Operation')
    end

    it 'keeps every line of the message out of markdown code-block indentation' do
      result = run(wait_test, client_id:)

      expect(result.result_message.lines.grep(/\A {4,}\S/)).to be_empty
    end
  end
end
