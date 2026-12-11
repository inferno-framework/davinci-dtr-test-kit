RSpec.describe DaVinciDTRTestKit::DTRFullEHRQuestionnaireResponseCorrectnessTest do
  let(:suite_id) { :dtr_full_ehr }
  let(:custom_questionnaire_package_response) do
    File.read(File.join(__dir__, '..', 'fixtures', 'dinner_questionnaire_package.json'))
  end
  let(:questionnaire_response) do
    File.read(File.join(__dir__, '..', 'fixtures', 'dinner_questionnaire_response_conformant.json'))
  end
  let(:bad_questionnaire_response) do
    File.read(File.join(__dir__, '..', 'fixtures', 'dinner_questionnaire_response_missing_answers.json'))
  end

  context 'when custom response workflow' do
    let(:runnable) do
      Class.new(described_class) do
        input :custom_questionnaire_package_response
        input :questionnaire_response, optional: true
      end
    end

    it 'passes if all required questions are answered and all questionnaire response items have an origin.source' do
      result = run(runnable, questionnaire_response:, custom_questionnaire_package_response:)
      expect(result.result).to eq('pass'), result.result_message
    end

    it 'skips if no questionnaire_response provided for validation' do
      result = run(runnable, custom_questionnaire_package_response:)
      expect(result.result).to eq('skip')
      expect(result.result_message).to include('QuestionnaireResponse input was blank')
    end

    it 'skips if the questionnaire referenced in the QR is not in the provided custom package response' do
      result = run(
        runnable, questionnaire_response:, custom_questionnaire_package_response: FHIR::Bundle.new.to_json
      )
      expect(result.result).to eq('skip')
      expect(result.result_message).to include("Couldn't find Questionnaire")
    end

    context 'when the QuestionnaireResponse names a version-specific canonical (url|version)' do
      def with_version(json, version)
        hash = JSON.parse(json)
        stack = [hash]
        until stack.empty?
          node = stack.pop
          if node.is_a?(Hash)
            node['version'] = version if node['resourceType'] == 'Questionnaire'
            stack.concat(node.values)
          elsif node.is_a?(Array)
            stack.concat(node)
          end
        end
        hash.to_json
      end

      let(:versioned_package) { with_version(custom_questionnaire_package_response, '1.0.0') }

      def qr_naming(version)
        qr = JSON.parse(questionnaire_response)
        qr['questionnaire'] = "#{qr['questionnaire']}|#{version}"
        qr.to_json
      end

      it 'finds the Questionnaire whose url and version match' do
        result = run(runnable, questionnaire_response: qr_naming('1.0.0'),
                               custom_questionnaire_package_response: versioned_package)
        expect(result.result).to eq('pass'), result.result_message
      end

      it 'skips when the package holds a different version' do
        result = run(runnable, questionnaire_response: qr_naming('2.0.0'),
                               custom_questionnaire_package_response: versioned_package)
        expect(result.result).to eq('skip')
        expect(result.result_message).to include("Couldn't find Questionnaire")
      end
    end

    it 'fails if a required answer is missing or all QR items do not have an origin.source' do
      result = run(
        runnable, questionnaire_response: bad_questionnaire_response,
                  custom_questionnaire_package_response:
      )
      expect(result.result).to eq('fail')
      expect(result.result_message).to include('QuestionnaireResponse is not correct')
    end
  end
end
