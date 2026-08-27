import UIKit

/// 网格单元：图标 + 名称 + 默认角标
final class AppCell: UICollectionViewCell {

    static let reuseID = "AppCell"

    private let iconView = UIImageView()
    private let nameLabel = UILabel()
    private let defaultBadge = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFill
        iconView.clipsToBounds = true
        iconView.layer.cornerRadius = 18
        contentView.addSubview(iconView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 12)
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingTail
        contentView.addSubview(nameLabel)

        defaultBadge.translatesAutoresizingMaskIntoConstraints = false
        defaultBadge.text = "默认"
        defaultBadge.font = .systemFont(ofSize: 9, weight: .semibold)
        defaultBadge.textColor = .white
        defaultBadge.backgroundColor = .systemBlue
        defaultBadge.textAlignment = .center
        defaultBadge.layer.cornerRadius = 6
        defaultBadge.clipsToBounds = true
        defaultBadge.isHidden = true
        iconView.addSubview(defaultBadge)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            iconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            iconView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            iconView.heightAnchor.constraint(equalTo: iconView.widthAnchor),

            nameLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 5),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            nameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),
            nameLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor),

            defaultBadge.topAnchor.constraint(equalTo: iconView.topAnchor, constant: -6),
            defaultBadge.trailingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            defaultBadge.widthAnchor.constraint(equalToConstant: 30),
            defaultBadge.heightAnchor.constraint(equalToConstant: 15)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with app: HTMLApp, isDefault: Bool) {
        nameLabel.text = app.name
        let iconURL = AppStore.shared.iconURL(for: app)
        iconView.image = UIImage(contentsOfFile: iconURL.path)
        defaultBadge.isHidden = !isDefault
    }
}
