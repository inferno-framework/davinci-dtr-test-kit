require 'davinci_dtr_test_kit/full_ehr/v2.2.0/standard/dtr_full_ehr_workflow_standard_group'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowStandard do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }

  # 2.1 as it is mounted in the suite, and its copy of the interaction wait test, which carries the
  # group's config.
  let(:mounted_group) do
    suite = Inferno::Repositories::TestSuites.new.find(suite_id)
    workflows_group = suite.groups.find { |group| group.id.to_s.end_with?('questionnaire_workflows') }
    workflows_group.groups.find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_workflow_standard') }
  end
  let(:wait_test) do
    mounted_group.groups.first.tests.find do |test|
      test.id.to_s.end_with?('dtr_full_ehr_v220_standard_interaction_wait')
    end
  end

  let(:package_bundle) do
    DaVinciDTRTestKit::FixtureLoader.instance[wait_test.config.options[:qp_response_template_fixture]]
      .parameter.first.resource
  end
  let(:questionnaire) { package_bundle.entry.map(&:resource).grep(FHIR::Questionnaire).first }

  def item_expression(item, extension_name)
    item.extension.find { |extension| extension.url.end_with?("sdc-questionnaire-#{extension_name}") }&.value
  end

  it 'retrieves the Questionnaire and then asks for the visual inspections in the Interaction group' do
    expect(mounted_group.groups.map(&:title)).to eq(['Interaction', '$questionnaire-package'])
    expect(mounted_group.groups.first.tests.map { |test| test.id.to_s.split('-').last })
      .to eq(%w[dtr_full_ehr_v220_standard_interaction_wait
                dtr_full_ehr_v220_standard_inspect_population
                dtr_full_ehr_v220_standard_inspect_calculation
                dtr_full_ehr_v220_standard_inspect_enable_when
                dtr_full_ehr_v220_standard_inspect_completion])
    expect(mounted_group.groups.first.tests.drop(1).map(&:visual_inspection?)).to all(be(true))
  end

  it "uses Inferno's Standard Questionnaire rather than tester-provided templates" do
    expect(wait_test.config.options[:qp_response_template_fixture])
      .to eq(File.join('standard', 'parameters_questionnaire_standard.json'))
    expect(mounted_group.inputs).to be_empty
  end

  it 'continues automatically once a $questionnaire-package request is received' do
    expect(wait_test.config.options[:continue_after_questionnaire_package]).to be(true)
    expect(wait_test.title).to eq('Retrieve the Standard Questionnaire')
    expect(wait_test.verifies_requirements).to be_empty
  end

  it 'asks the tester to launch DTR, without an attestation' do
    result = run(wait_test, { client_id: 'standard_group_spec_client_id' })

    expect(result.result).to eq('wait'), result.result_message
    expect(result.result_message)
      .to start_with("Inferno will wait while the tester uses the DTR client to retrieve Inferno's Standard")
    expect(result.result_message)
      .to include('Inferno continues automatically once the DTR client requests the Questionnaire.')
    expect(result.result_message).to match(%r{\[click here\]\(\S+/resume_pass\?token=standard_group_spec_client_id\)})
    expect(result.result_message).to_not include('I attest that')
  end

  it 'returns a standard Questionnaire with no meta.profile and a starting QuestionnaireResponse' do
    expect(questionnaire.meta).to be_nil
    expect(questionnaire.extension.map(&:url))
      .to eq(['http://hl7.org/fhir/uv/sdc/StructureDefinition/sdc-questionnaire-launchContext'])

    questionnaire_response = package_bundle.entry.map(&:resource).grep(FHIR::QuestionnaireResponse).first
    expect(questionnaire_response.questionnaire).to eq(questionnaire.url)
    expect(questionnaire_response.status).to eq('in-progress')
  end

  it 'has one item each with an initialExpression, candidateExpression, and calculatedExpression using FHIRPath' do
    items = questionnaire.item.index_by(&:linkId)
    expect(items.keys).to eq(%w[last-name first-name full-name add-comment comment])

    initial = item_expression(items['last-name'], 'initialExpression')
    candidate = item_expression(items['first-name'], 'candidateExpression')
    calculated = item_expression(items['full-name'], 'calculatedExpression')
    expect([initial, candidate, calculated].map(&:language)).to all(eq('text/fhirpath'))
    expect(initial.expression).to eq('%patient.name.first().family')
    expect(candidate.expression).to eq('%patient.name.given')
    expect(calculated.expression).to include("linkId = 'first-name'", "linkId = 'last-name'")
    expect(items['full-name'].readOnly).to be(true)
  end

  it 'asks for every name as a string, including the one with candidates' do
    expect(questionnaire.item.map(&:type)).to eq(%w[string string string boolean string])
  end

  it 'has required items to validate, including one that is only enabled by another answer' do
    items = questionnaire.item.index_by(&:linkId)
    expect(items.values.select(&:required).map(&:linkId)).to eq(%w[last-name first-name comment])

    min_length = items['comment'].extension.find { |extension| extension.url.end_with?('/minLength') }
    expect(min_length.valueInteger).to eq(5)

    enable_when = items['comment'].enableWhen.first
    expect(enable_when.question).to eq('add-comment')
    expect(enable_when.operator).to eq('=')
    expect(enable_when.answerBoolean).to be(true)
  end
end
